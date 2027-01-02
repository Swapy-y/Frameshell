#!/usr/bin/env python3
# speech.py - speech to text (hold SUPER + Backspace): records the microphone while the keys
# are held, turns what you said into text with OpenAI's Whisper model - run on this computer
# by whisper.cpp (whisper-server / whisper-cli, Arch's whisper-cpp package): nothing is sent
# anywhere - types it into the focused window and puts it on the clipboard.
#
# services/Speech.qml starts it once (while speech to text is on) and talks to it over
# stdin / stdout, one line each:
#
#   in   start [live]            start recording (and load the model meanwhile); "live": say what
#                                was heard so far while it is still recording ("partial")
#        stop                    stop recording, then turn it into text
#        cancel                  forget the recording / the text on its way
#        type <json string>      put the text into the focused window, and on the clipboard
#        copy <json string>      only put it on the clipboard
#        unload                  free the model now
#
#   out  listening               recording
#        level <0..1>            how loud it is now, 25 times a second (the waveform)
#        partial <json>          (live) the words so far: {"sure": ..., "maybe": ...} - the "maybe"
#                                ones at the end can still change
#        working                 turning it into text
#        text <json string>      what you said ("" = nothing was heard)
#        typed <input|wtype|clipboard|failed>   how the text went in (clipboard: only copied;
#                                failed: not even that)
#        error <what>            model   the speech model is not there (scripts/speech-model.sh)
#                                engine  whisper.cpp is not installed (whisper-cpp)
#                                mic     no microphone could be recorded
#                                silent  the microphone sent only silence (muted?)
#                                failed  whisper.cpp could not turn it into text
#
# The model: whisper-server keeps it loaded between uses - started when you press the keys
# (it loads while you talk), stopped `--idle` seconds after the last use. Should the server
# not work, whisper-cli does it (it loads the model each time). GPU first (whisper.cpp's
# Vulkan / CUDA backend, when ggml has one); if that fails, on the CPU.
#
# Live words: while you talk, what was recorded so far goes through the model again and again
# (whisper-server only; about twice a second with a quick graphics card). A word two rounds in a
# row agree on is "sure". After a pause in a long recording the part before it is kept as it is,
# so a round never has much to do. The text that is typed in the end is always worked out anew
# from the whole recording. On a computer too slow for it the live words stop by themselves.
#
# It ends when its stdin closes (the shell quits or reloads) and takes the model with it.
# What happens is written to --log (~/.local/state/frameshell/speech.log).
#
# Test without the shell:   python3 speech.py --model ~/.local/share/frameshell/whisper/ggml-...bin
#   then type  start  - talk -  stop  (the levels and the text are printed)
import argparse
import array
import http.client
import io
import json
import math
import os
import re
import select
import shlex
import shutil
import signal
import socket
import subprocess
import sys
import tempfile
import threading
import time
import uuid
import wave

RATE = 16000                # whisper.cpp wants 16 kHz mono 16-bit PCM
FRAME = 640                 # samples per level: 40 ms, 25 levels a second
FRAME_BYTES = FRAME * 2
TAIL = 0.2                  # seconds still recorded after the keys are let go (the last word)
MIN_SECONDS = 0.3           # shorter than this: only a tap, nothing to turn into text
MIN_VOICED = 4              # frames (160 ms) that must sound like a voice, else nothing was said
LIVE_FIRST = 0.7            # seconds of recording before the first live words
LIVE_EVERY = 0.45           # ... and at least this long between two rounds (and as long as a round takes)
LIVE_SLOW = 2.5             # two rounds in a row longer than this: too slow, no live words
LIVE_CUT = 12.0             # seconds: a longer part is cut at a pause
LIVE_PAUSE = 11             # frames (0.44 s) without a voice: a pause
LOG_MAX = 512 * 1024


class Log:
    def __init__(self, path):
        self.path = path
        self.f = None
        if not path:
            return
        try:
            os.makedirs(os.path.dirname(path), exist_ok=True)
            mode = "w" if os.path.exists(path) and os.path.getsize(path) > LOG_MAX else "a"
            self.f = open(path, mode, buffering=1, encoding="utf-8", errors="replace")
        except OSError:
            self.f = None

    def __call__(self, *parts):
        if self.f:
            try:
                self.f.write(time.strftime("%Y-%m-%d %H:%M:%S ") + " ".join(str(p) for p in parts) + "\n")
            except OSError:
                pass

    def fileno(self):
        return self.f.fileno() if self.f else None


_out = threading.Lock()


def emit(*parts):
    with _out:
        try:
            sys.stdout.write(" ".join(parts) + "\n")
            sys.stdout.flush()
        except (BrokenPipeError, OSError):
            pass


def die_with_parent():
    """SIGTERM when the shell goes away, even if it could not close our stdin"""
    try:
        import ctypes
        ctypes.CDLL(None, use_errno=True).prctl(1, signal.SIGTERM)    # PR_SET_PDEATHSIG
    except (OSError, AttributeError, ImportError):
        pass


def free_port():
    s = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
    try:
        s.bind(("127.0.0.1", 0))
        return s.getsockname()[1]
    finally:
        s.close()


def stop_process(p, wait=2.0):
    if p is None or p.poll() is not None:
        return
    try:
        p.terminate()
        p.wait(wait)
    except subprocess.TimeoutExpired:
        p.kill()
        try:
            p.wait(1)
        except subprocess.TimeoutExpired:
            pass
    except OSError:
        pass


# ── what Whisper hears but nobody said ──────────────────────────────────────────
# [BLANK_AUDIO], [Music], (silence), (upbeat music) ...: sounds, not words
_SOUND = re.compile(r"\[[^\]]*\]|\*[^*]*\*|\((?:[a-z ]+ )?(?:music|silence|applause|laughs?|laughter|"
                    r"sighs?|coughs?|noise|inaudible|blank[_ ]audio|static|beeping|breathing|"
                    r"clears throat|wind|typing|keyboard clicking|clicking)\)", re.IGNORECASE)
# ... and what it makes up from almost-silence (only dropped when hardly anything was heard)
_PHANTOM = {"you", "thank you.", "thank you", "thanks for watching!", "thanks for watching.",
            "thank you for watching.", "bye.", "bye!", "okay.", ".", "so", "uh", "um", "hmm"}


def clean(text, voiced):
    text = _SOUND.sub(" ", text or "")
    text = re.sub(r"\s+", " ", text).strip()
    if voiced < 12 and text.lower() in _PHANTOM:
        return ""
    if not re.search(r"\w", text):
        return ""
    return text


def wav(pcm):
    """the recording as a .wav file, in memory"""
    f = io.BytesIO()
    with wave.open(f, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(pcm)
    return f.getvalue()


def agreed(before, now):
    """how many words at the start of `now` were the same in the round before"""
    def plain(w):
        return re.sub(r"[^\w]", "", w).lower()
    n = 0
    for a, b in zip(before, now):
        if plain(a) != plain(b):
            break
        n += 1
    return n


class Levels:
    """how loud each 40 ms is, 0..1, against the room's own noise (the waveform), and how
    many of them sounded like a voice"""

    def __init__(self):
        self.noise = -60.0          # the room (dBFS): follows quiet moments quickly, loud ones slowly
        self.peak = -30.0           # the loudest of late (dBFS): the top of the waveform
        self.voiced = 0
        self.voices = bytearray()   # for every frame: 1 = sounded like a voice
        self.loudest = -120.0

    def frame(self, pcm):
        a = array.array("h")
        a.frombytes(pcm)
        if sys.byteorder == "big":
            a.byteswap()
        rms = math.sqrt(sum(s * s for s in a) / max(1, len(a)))
        db = 20 * math.log10(rms / 32768 + 1e-6)
        self.loudest = max(self.loudest, db)
        if db < self.noise:
            self.noise += (db - self.noise) * 0.3
        else:
            self.noise += min(db - self.noise, 20) * 0.004
        self.noise = min(-30.0, max(-85.0, self.noise))
        if db > self.peak:
            self.peak = db
        else:
            self.peak -= 0.08                       # 2 dB a second
        floor = self.noise + 5
        top = max(self.peak, floor + 22)
        level = min(1.0, max(0.0, (db - floor) / (top - floor)))
        voice = db > self.noise + 10 and db > -62
        self.voiced += voice
        self.voices.append(voice)
        return level ** 1.15


class Speech:
    def __init__(self, a):
        self.a = a
        self.log = Log(a.log)
        self.cli = shutil.which(a.cli) if a.cli else None
        self.server_bin = shutil.which(a.server) if a.server and a.idle > 0 else None
        self.threads = str(max(4, min(8, (os.cpu_count() or 4) // 2)))
        self.tmp = os.environ.get("XDG_RUNTIME_DIR") or tempfile.gettempdir()

        self.rec = None             # the recorder (parec ...)
        self.recorders = []         # the ones still to try
        self.got_audio = False
        self.pcm = bytearray()
        self.pending = bytearray()  # not a whole frame yet
        self.levels = None
        self.listening = False
        self.started = 0.0
        self.stop_at = None         # monotonic time the recording ends (TAIL after "stop")
        self.busy = 0               # transcriptions running (busy_lock)
        self.busy_lock = threading.Lock()
        self.job = 0                # a new start / cancel makes older results stale

        self.live = False           # live words wanted for this recording
        self.live_busy = False      # a round is running
        self.live_at = 0.0          # monotonic time of the next one
        self.live_slow = 0          # rounds in a row that took too long (2: no more of them)
        self.live_from = 0          # frame the next round starts at: before it the words are settled
        self.live_done = ""         # ... these
        self.live_words = []        # what the last round heard after them
        self.live_conn = None       # its connection, to cut it when the keys are let go

        self.lock = threading.Lock()        # the server
        self.server = None
        self.port = 0
        self.server_up = False      # it answered once
        self.server_broken = False
        self.gpu = True
        self.last_use = time.monotonic()
        self.closing = False
        # started from the main thread, whisper-server gets SIGTERM should this script die
        # without cleaning up (PR_SET_PDEATHSIG follows the thread that started it)
        self.setpriv = shutil.which("setpriv")

    # ── commands ───────────────────────────────────────────────────────────────
    def command(self, line):
        cmd, _, rest = line.partition(" ")
        if cmd == "start":
            self.start(rest.strip() == "live")
        elif cmd == "stop":
            if self.listening and self.stop_at is None:
                self.stop_at = time.monotonic() + TAIL
                self.cut_live()
                emit("working")
        elif cmd == "cancel":
            self.job += 1
            self.cut_live()
            if self.listening:
                self.end_recording()
            emit("canceled")
        elif cmd in ("type", "copy"):
            try:
                text = json.loads(rest)
            except ValueError:
                text = ""
            if isinstance(text, str) and text:
                threading.Thread(target=self.put, args=(text, cmd == "copy"), daemon=True).start()
            else:
                emit("typed", "none")
        elif cmd == "unload":
            self.unload()

    def start(self, live=False):
        if self.listening:
            return
        self.job += 1
        if not os.path.isfile(self.a.model):
            self.log("model not found:", self.a.model)
            emit("error", "model")
            return
        if not self.cli and not self.server_bin:
            self.log("whisper-cli / whisper-server not found")
            emit("error", "engine")
            return
        self.pcm = bytearray()
        self.pending = bytearray()
        self.levels = Levels()
        self.got_audio = False
        self.recorders = self.recorder_commands()
        if not self.next_recorder():
            emit("error", "mic")
            return
        self.listening = True
        self.started = time.monotonic()
        self.stop_at = None
        self.last_use = self.started
        self.live = live
        self.live_at = self.started + LIVE_FIRST
        self.live_from, self.live_done, self.live_words = 0, "", []
        emit("listening")
        # the model loads while you talk
        if self.server_bin and not self.server_broken:
            self.ensure_server()

    def recorder_commands(self):
        out = []
        custom = os.environ.get("FRAMESHELL_SPEECH_RECORDER")
        if custom:
            out.append(shlex.split(custom))
        if shutil.which("parec"):
            out.append(["parec", "--raw", "--format=s16le", "--rate=%d" % RATE, "--channels=1",
                        "--latency-msec=30", "--client-name=Frameshell", "--stream-name=Speech to text",
                        "--property=application.icon_name=audio-input-microphone"])
        if shutil.which("ffmpeg"):
            out.append(["ffmpeg", "-nostdin", "-hide_banner", "-loglevel", "error", "-f", "pulse",
                        "-fragment_size", str(FRAME_BYTES), "-i", "default", "-ac", "1", "-ar", str(RATE),
                        "-f", "s16le", "-"])
        return out

    def next_recorder(self):
        while self.recorders:
            cmd = self.recorders.pop(0)
            try:
                self.rec = subprocess.Popen(cmd, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE,
                                            stderr=self.log.fileno() or subprocess.DEVNULL)
                os.set_blocking(self.rec.stdout.fileno(), False)
                self.log("recording with", cmd[0])
                return True
            except OSError as e:
                self.log("cannot start", cmd[0], e)
        self.rec = None
        return False

    # ── recording ──────────────────────────────────────────────────────────────
    def read_audio(self):
        try:
            data = os.read(self.rec.stdout.fileno(), 65536)
        except BlockingIOError:
            return
        except OSError:
            data = b""
        if not data:
            # the recorder ended by itself: try the next one, if this one never gave anything
            stop_process(self.rec, 0.5)
            self.rec = None
            if not self.got_audio and self.listening and self.next_recorder():
                return
            if self.listening:
                if self.got_audio:
                    self.finish()
                else:
                    self.listening = False
                    emit("error", "mic")
            return
        self.got_audio = True
        self.pcm += data
        self.pending += data
        while len(self.pending) >= FRAME_BYTES:
            frame = bytes(self.pending[:FRAME_BYTES])
            del self.pending[:FRAME_BYTES]
            level = self.levels.frame(frame)
            if self.stop_at is None:
                emit("level", "%.3f" % level)

    def end_recording(self):
        """stop the recorder and keep what it still had"""
        rec, self.rec = self.rec, None
        self.listening = False
        self.stop_at = None
        if rec is None:
            return
        try:
            rec.send_signal(signal.SIGTERM)
        except OSError:
            pass
        deadline = time.monotonic() + 0.3
        fd = rec.stdout.fileno()
        while time.monotonic() < deadline:
            r = select.select([fd], [], [], max(0.0, deadline - time.monotonic()))[0]
            if not r:
                break
            try:
                data = os.read(fd, 65536)
            except BlockingIOError:
                continue
            except OSError:
                break
            if not data:
                break
            self.pcm += data
        stop_process(rec, 0.5)
        try:
            rec.stdout.close()
        except OSError:
            pass

    def finish(self):
        """the keys were let go (+ TAIL): turn it into text"""
        self.end_recording()
        seconds = len(self.pcm) / 2 / RATE
        voiced = self.levels.voiced if self.levels else 0
        loudest = self.levels.loudest if self.levels else -120
        self.log("recorded %.2f s, %d voiced frames, loudest %.1f dB" % (seconds, voiced, loudest))
        if seconds < MIN_SECONDS:
            emit("text", '""')
            return
        if loudest < -75:
            emit("error", "silent")
            return
        if voiced < MIN_VOICED:
            emit("text", '""')
            return
        pcm, self.pcm = bytes(self.pcm), bytearray()
        with self.busy_lock:
            self.busy += 1
        self.last_use = time.monotonic()
        threading.Thread(target=self.transcribe, args=(pcm, voiced, self.job), daemon=True).start()

    # ── turning it into text ───────────────────────────────────────────────────
    def transcribe(self, pcm, voiced, job):
        t0 = time.monotonic()
        path = os.path.join(self.tmp, "frameshell-speech-%d-%d.wav" % (os.getpid(), job))
        text = None
        try:
            # a moment of silence after the last word: Whisper ends sentences better
            pcm += b"\0\0" * int(RATE * 0.25)
            audio = wav(pcm)
            if self.server_bin and not self.server_broken:
                text = self.via_server(audio, job)
            if text is None and self.cli and job == self.job:
                with open(path, "wb") as f:
                    f.write(audio)
                text = self.via_cli(path)
        except Exception as e:      # never leave the shell waiting
            self.log("transcribe:", repr(e))
            text = None
        finally:
            try:
                os.unlink(path)
            except OSError:
                pass
            with self.busy_lock:
                self.busy -= 1
            self.last_use = time.monotonic()
        if job != self.job:
            return
        if text is None:
            emit("error", "failed")
            return
        text = clean(text, voiced)
        self.log("text in %.2f s: %d chars" % (time.monotonic() - t0, len(text)))
        if self.a.space and text:
            text += " "
        emit("text", json.dumps(text))

    def server_command(self, port):
        cmd = [self.server_bin, "-m", self.a.model, "--host", "127.0.0.1", "--port", str(port),
               "-l", self.a.language, "-t", self.threads]
        if not self.gpu:
            cmd.append("-ng")
        return cmd

    def ensure_server(self):
        with self.lock:
            if self.server is not None:
                code = self.server.poll()
                if code is None:
                    return True
                # it ended by itself (unload() forgets it first): before it ever answered, most
                # likely the GPU - once more on the CPU; on the CPU too: whisper-cli does it
                self.log("whisper-server ended (%s)" % code)
                self.server = None
                if not self.server_up:
                    if self.gpu:
                        self.gpu = False
                    else:
                        self.server_broken = True
            if self.server_broken or not self.server_bin or self.closing:
                return False
            self.port = free_port()
            cmd = self.server_command(self.port)
            if self.setpriv:
                cmd = [self.setpriv, "--pdeathsig", "TERM", "--"] + cmd
            try:
                self.server = subprocess.Popen(cmd, stdin=subprocess.DEVNULL,
                                               stdout=self.log.fileno() or subprocess.DEVNULL,
                                               stderr=self.log.fileno() or subprocess.DEVNULL,
                                               start_new_session=True)
            except OSError as e:
                self.log("cannot start whisper-server:", e)
                self.server = None
                self.server_broken = True
                return False
            self.server_up = False
            self.log("whisper-server started (port %d%s)" % (self.port, "" if self.gpu else ", CPU only"))
            return True

    @staticmethod
    def form(audio):
        """the recording as whisper-server takes it: (content type, body)"""
        b = uuid.uuid4().hex
        body = b""
        for k, v in (("response_format", "json"), ("suppress_non_speech", "true"), ("suppress_nst", "true")):
            body += ("--%s\r\nContent-Disposition: form-data; name=\"%s\"\r\n\r\n%s\r\n" % (b, k, v)).encode()
        body += ("--%s\r\nContent-Disposition: form-data; name=\"file\"; filename=\"speech.wav\"\r\n"
                 "Content-Type: audio/wav\r\n\r\n" % b).encode() + audio + ("\r\n--%s--\r\n" % b).encode()
        return "multipart/form-data; boundary=" + b, body

    def via_server(self, audio, job):
        """the text, or None (then whisper-cli does it)"""
        kind, body = self.form(audio)
        deadline = time.monotonic() + self.a.load_timeout
        ended = 0                   # servers that ended under this request
        while True:
            if job != self.job:
                return None             # canceled, or the shell is going
            with self.lock:
                server, port, broken = self.server, self.port, self.server_broken
            if broken:
                return None
            if server is None or server.poll() is not None:
                # not running (yet): the main loop starts it (tick), only ever there
                if time.monotonic() > deadline:
                    self.server_broken = True
                    return None
                time.sleep(0.05)
                continue
            try:
                conn = http.client.HTTPConnection("127.0.0.1", port, timeout=300)
                conn.request("POST", "/inference", body, {"Content-Type": kind})
                res = conn.getresponse()
                data = res.read()
                conn.close()
            except (ConnectionRefusedError, ConnectionResetError, http.client.RemoteDisconnected):
                # still loading the model (it listens once it has it) - or it ended (ensure_server
                # starts it again, on the CPU if it never answered)
                if server.poll() is not None:
                    ended += 1
                    if ended > 2:
                        self.server_broken = True
                        return None
                    time.sleep(0.05)
                    continue
                if time.monotonic() > deadline:
                    self.log("whisper-server did not start in time")
                    self.unload()
                    self.server_broken = True
                    return None
                time.sleep(0.05)
                continue
            except (OSError, http.client.HTTPException) as e:
                self.log("whisper-server:", repr(e))
                return None
            self.server_up = True
            if res.status != 200:
                self.log("whisper-server answered", res.status, data[:200])
                return None
            try:
                answer = json.loads(data.decode("utf-8", "replace"))
            except ValueError:
                return data.decode("utf-8", "replace")
            if isinstance(answer, dict) and "error" in answer:
                self.log("whisper-server error:", answer.get("error"))
                return None
            return answer.get("text", "") if isinstance(answer, dict) else ""

    # ── live words ─────────────────────────────────────────────────────────────
    def live_round(self, now):
        """(the main loop, while recording) time for another round?"""
        if not self.live or self.live_busy or self.live_slow >= 2 or now < self.live_at or \
                self.stop_at is not None or not self.server_bin or self.server_broken or self.server is None:
            return
        voices = self.levels.voices
        first, last = self.live_from, len(voices)
        if sum(voices[first:]) < MIN_VOICED:
            return
        cut = None
        if (last - first) * FRAME > LIVE_CUT * RATE:
            # a long part: up to the last pause in it, that much is settled then
            run = 0
            for i in range(last - 1, first + int(3 * RATE / FRAME), -1):
                run = 0 if voices[i] else run + 1
                if run >= LIVE_PAUSE:
                    cut = i + run // 2
                    break
        end = cut or last
        pcm = bytes(self.pcm[first * FRAME_BYTES:end * FRAME_BYTES])
        self.live_busy = True
        threading.Thread(target=self.live_listen, args=(pcm, sum(voices[first:end]), cut, self.job), daemon=True).start()

    def live_listen(self, pcm, voiced, cut, job):
        t0 = time.monotonic()
        text = None
        try:
            kind, body = self.form(wav(pcm + b"\0\0" * int(RATE * 0.2)))
            conn = http.client.HTTPConnection("127.0.0.1", self.port, timeout=30)
            conn.connect()
            self.live_conn = conn
            try:
                conn.request("POST", "/inference", body, {"Content-Type": kind})
                res = conn.getresponse()
                answer = json.loads(res.read().decode("utf-8", "replace")) if res.status == 200 else None
                if isinstance(answer, dict) and isinstance(answer.get("text"), str):
                    text = clean(answer["text"], voiced)
                    self.server_up = True
            finally:
                self.live_conn = None
                conn.close()
        except (OSError, http.client.HTTPException, ValueError, AttributeError):
            pass                            # still loading the model, or cut off: the next round does it
        took = time.monotonic() - t0
        if text is not None and job == self.job and self.listening and self.stop_at is None:
            self.live_slow = self.live_slow + 1 if took > LIVE_SLOW else 0
            if self.live_slow >= 2:
                self.log("live words: %.1f s for %.1f s of speech is too slow, switched off" % (took, len(pcm) / FRAME_BYTES * FRAME / RATE))
            words = text.split()
            if cut is not None:
                # (what the round before heard after the pause stays on the screen until the next one)
                self.live_done = (self.live_done + " " + text).strip()
                self.live_from, self.live_words = cut, self.live_words[len(words):]
                sure, maybe = self.live_done, " ".join(self.live_words)
            else:
                n = agreed(self.live_words, words)
                self.live_words = words
                sure, maybe = (self.live_done + " " + " ".join(words[:n])).strip(), " ".join(words[n:])
            if sure or maybe:
                emit("partial", json.dumps({"sure": sure, "maybe": maybe}))
        self.live_at = time.monotonic() + max(LIVE_EVERY, took)
        self.live_busy = False

    def cut_live(self):
        """the keys were let go: the model has the whole recording to do now, not another round"""
        conn = self.live_conn
        if conn is not None and conn.sock is not None:
            try:
                conn.sock.shutdown(socket.SHUT_RDWR)
            except (OSError, AttributeError):
                pass

    def via_cli(self, path):
        base = path[:-4]
        tries = [True, False] if self.gpu else [False]
        for gpu in tries:
            cmd = [self.cli, "-m", self.a.model, "-f", path, "-l", self.a.language, "-t", self.threads,
                   "-nt", "-np", "-otxt", "-of", base]
            if not gpu:
                cmd.append("-ng")
            try:
                r = subprocess.run(cmd, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE,
                                   stderr=self.log.fileno() or subprocess.DEVNULL, timeout=300)
            except (OSError, subprocess.TimeoutExpired) as e:
                self.log("whisper-cli:", repr(e))
                return None
            if r.returncode == 0:
                try:
                    with open(base + ".txt", encoding="utf-8", errors="replace") as f:
                        text = f.read()
                    os.unlink(base + ".txt")
                except OSError:
                    text = r.stdout.decode("utf-8", "replace")
                return text
            self.log("whisper-cli ended with", r.returncode, "" if gpu else "(CPU only)")
            if gpu:
                self.gpu = False
        return None

    def unload(self):
        with self.lock:
            server, self.server = self.server, None
        if server is not None and server.poll() is None:
            self.log("whisper-server stopped")
        stop_process(server)

    # ── putting the text in ────────────────────────────────────────────────────
    def copy(self, text):
        """the text to the clipboard (wl-copy goes on in the background to hand it out)"""
        p = None
        try:
            p = subprocess.Popen(["wl-copy"], stdin=subprocess.PIPE, stdout=subprocess.DEVNULL,
                                 stderr=subprocess.DEVNULL)
            p.communicate(text.encode("utf-8"), timeout=3)
            if p.returncode == 0:
                return True
            self.log("wl-copy ended with", p.returncode)
        except (OSError, subprocess.TimeoutExpired) as e:
            self.log("copying the text:", repr(e))
            stop_process(p, 0.5)
        return False

    def type(self, text):
        """the text into the focused window: how it went in, or None"""
        quiet = dict(stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        try:
            # the way an input method does (emoji-insert.py: GTK and Qt apps, Firefox, kitty ...)
            here = os.path.dirname(os.path.abspath(__file__))
            r = subprocess.run([sys.executable, "-I", os.path.join(here, "emoji-insert.py"), text],
                               timeout=5, **quiet)
            if r.returncode == 0:
                return "input"
            if shutil.which("wtype"):
                # apps that don't say they have a text field (Electron, X11): typed as keys
                r = subprocess.run(["wtype", "--", text], timeout=30, **quiet)
                if r.returncode == 0:
                    return "wtype"
        except (OSError, subprocess.TimeoutExpired) as e:
            self.log("typing the text:", repr(e))
        return None

    def put(self, text, copy_only):
        # always copied, also when it is typed: it is there to paste once more, or should the
        # window have had no text field after all
        copied = self.copy(text)
        how = None if copy_only else self.type(text)
        emit("typed", how or ("clipboard" if copied else "failed"))

    # ── the loop ───────────────────────────────────────────────────────────────
    def tick(self):
        now = time.monotonic()
        # whisper-server is needed but not running: it ended by itself (the GPU, most likely:
        # ensure_server starts it on the CPU then), or it was unloaded. Only started here, in
        # the main thread (see self.setpriv).
        if (self.listening or self.busy) and self.server_bin and not self.server_broken and \
                (self.server is None or self.server.poll() is not None):
            self.ensure_server()
        if self.listening:
            if self.stop_at is not None and now >= self.stop_at:
                self.finish()
            elif self.stop_at is None and now - self.started > self.a.max_seconds:
                self.stop_at = now
                self.cut_live()
                emit("working")
            else:
                self.live_round(now)
        elif self.server is not None and self.busy == 0 and now - self.last_use > self.a.idle:
            self.unload()

    def run(self):
        stdin = sys.stdin.fileno()
        buf = b""
        while True:
            fds = [stdin]
            if self.rec is not None:
                fds.append(self.rec.stdout.fileno())
            timeout = 0.05 if self.stop_at is not None or self.busy else 1.0
            r = select.select(fds, [], [], timeout)[0]
            if stdin in r:
                data = os.read(stdin, 65536)
                if not data:
                    return                              # the shell is gone
                buf += data
                while b"\n" in buf:
                    line, buf = buf.split(b"\n", 1)
                    line = line.decode("utf-8", "replace").strip()
                    if line:
                        self.command(line)
            if self.rec is not None and self.rec.stdout.fileno() in r:
                self.read_audio()
            self.tick()

    def shutdown(self):
        self.closing = True
        self.job += 1
        if self.rec is not None:
            stop_process(self.rec, 0.5)
        self.unload()


def main():
    p = argparse.ArgumentParser(description="speech to text for the shell (see the top of this file)")
    p.add_argument("--model", required=True, help="the ggml model file (ggml-<name>.bin)")
    p.add_argument("--language", default="en", help="spoken language: en, pl, de ... or auto")
    p.add_argument("--idle", type=float, default=300, help="seconds the model stays loaded after a use (0: whisper-cli each time)")
    p.add_argument("--max-seconds", type=float, default=120, help="the longest recording")
    p.add_argument("--load-timeout", type=float, default=90, help="seconds whisper-server may take to load the model")
    p.add_argument("--space", action="store_true", help="a space after the text (the next one doesn't stick to it)")
    p.add_argument("--cli", default="whisper-cli")
    p.add_argument("--server", default="whisper-server")
    p.add_argument("--log", default="")
    a = p.parse_args()

    die_with_parent()
    s = Speech(a)

    def bye(*_):
        raise SystemExit(0)
    signal.signal(signal.SIGTERM, bye)
    signal.signal(signal.SIGHUP, bye)
    s.log("ready: model %s, language %s, %s" % (os.path.basename(a.model), a.language,
          "whisper-server" if s.server_bin else ("whisper-cli" if s.cli else "no whisper.cpp")))
    try:
        s.run()
    except KeyboardInterrupt:
        pass
    finally:
        s.shutdown()


if __name__ == "__main__":
    main()
