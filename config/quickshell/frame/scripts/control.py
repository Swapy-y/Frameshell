#!/usr/bin/env python3
# control.py - the AI's eyes and hands (scripts/ai.py, Control mode): takes pictures of the
# screen, moves the pointer, clicks, scrolls and types.
#
# Everything goes through Hyprland itself, the way a real mouse and keyboard would - no root,
# no background service, no /dev/uinput:
#   pictures   grim (wlr-screencopy)
#   pointer    Wayland's wlr-virtual-pointer
#   keyboard   Wayland's virtual-keyboard, with a US keymap and the real key codes, so the
#              shell's SUPER shortcuts work too. Characters that are not on a US keyboard
#              (ą, €, 你 ...) are put on spare keys of it for as long as they are typed.
#   windows    Hyprland's socket (what `hyprctl` talks to)
#
# Needs nothing but Python and grim: like emoji-insert.py it speaks the few Wayland messages
# it needs itself.
#
# Try it by hand (it moves your pointer!):
#   python3 control.py shot picture.jpg     python3 control.py move 400 300
#   python3 control.py click 400 300        python3 control.py type "hello"
#   python3 control.py key ctrl+l           python3 control.py scroll down 3
import array
import json
import os
import select
import shutil
import socket
import struct
import subprocess
import sys
import time


class ControlError(Exception):
    """something that cannot be done; the text says why (the AI and the log get it)"""


# ── Hyprland ────────────────────────────────────────────────────────────────────
def hypr(command, timeout=2.0):
    """what `hyprctl` prints for a command ("j/monitors", "dispatch ..."); "" without Hyprland"""
    sig = os.environ.get("HYPRLAND_INSTANCE_SIGNATURE")
    if not sig:
        return ""
    path = os.path.join(os.environ.get("XDG_RUNTIME_DIR", "/tmp"), "hypr", sig, ".socket.sock")
    try:
        with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as s:
            s.settimeout(timeout)
            s.connect(path)
            s.sendall(command.encode("utf-8"))
            out = b""
            while True:
                data = s.recv(65536)
                if not data:
                    break
                out += data
            return out.decode("utf-8", "replace")
    except OSError:
        return ""


def hypr_json(command, fallback):
    try:
        value = json.loads(hypr("j/" + command))
    except ValueError:
        return fallback
    return value if isinstance(value, type(fallback)) else fallback


class Screen:
    """one monitor: where it is in the layout, in layout pixels"""

    def __init__(self, name=""):
        monitors = hypr_json("monitors", [])
        m = next((m for m in monitors if m.get("name") == name), None) or \
            next((m for m in monitors if m.get("focused")), None) or (monitors[0] if monitors else None)
        if m is None:
            raise ControlError("Hyprland did not say what screens there are")
        scale = m.get("scale") or 1
        w, h = m["width"] / scale, m["height"] / scale
        if (m.get("transform") or 0) % 2:       # turned by 90 degrees
            w, h = h, w
        self.name, self.scale = m["name"], scale
        self.x, self.y, self.w, self.h = m["x"], m["y"], round(w), round(h)


def windows():
    """the windows, the one used last first"""
    out = [w for w in hypr_json("clients", []) if w.get("mapped") and not w.get("hidden")]
    out.sort(key=lambda w: w.get("focusHistoryID", 0) if w.get("focusHistoryID", -1) >= 0 else 999)
    return out


def active_window():
    return hypr_json("activewindow", {})


def locked():
    return "true" in hypr("j/locked").lower()


def layers():
    """the names of the surfaces over the windows now (the shell's: frame-auth, frame-confirm ...)"""
    names = set()
    for monitor in hypr_json("layers", {}).values():
        for level in (monitor.get("levels") or {}).values():
            names.update(s.get("namespace", "") for s in level)
    return names


# ── pictures ────────────────────────────────────────────────────────────────────
def image_size(data):
    """(type, width, height) of a JPEG or PNG"""
    if data[:8] == b"\x89PNG\r\n\x1a\n":
        return ("image/png",) + struct.unpack(">II", data[16:24])
    if data[:2] == b"\xff\xd8":
        i = 2
        while i + 9 < len(data):
            if data[i] != 0xFF:
                break
            marker = data[i + 1]
            size = struct.unpack(">H", data[i + 2:i + 4])[0]
            if 0xC0 <= marker <= 0xCF and marker not in (0xC4, 0xC8, 0xCC):
                h, w = struct.unpack(">HH", data[i + 5:i + 9])
                return "image/jpeg", w, h
            i += 2 + size
    raise ControlError("the picture of the screen could not be read")


def take_picture(screen, longest, box=None):
    """the screen (or `box` of it: x, y, w, h in layout pixels from its corner), at most
    `longest` pixels on its long side: (type, width, height, bytes)"""
    if not shutil.which("grim"):
        raise ControlError("grim is not installed (sudo pacman -S grim): it takes the pictures of the screen")
    w, h = (box[2], box[3]) if box else (screen.w, screen.h)
    factor = longest / max(w, h)
    if not box:
        factor = min(factor, screen.scale)      # never bigger than the real pixels
    where = ["-g", "%d,%d %dx%d" % (screen.x + box[0], screen.y + box[1], w, h)] if box else ["-o", screen.name]
    why = ""
    for kind in (["-t", "jpeg", "-q", "85"], ["-t", "png"]):        # (a grim built without JPEG: PNG)
        cmd = ["grim", "-c", "-s", "%.5f" % factor] + kind + where + ["-"]
        try:
            r = subprocess.run(cmd, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=10)
        except (OSError, subprocess.TimeoutExpired) as e:
            why = str(e)
            continue
        if r.returncode == 0 and r.stdout:
            return image_size(r.stdout) + (r.stdout,)
        why = r.stderr.decode("utf-8", "replace").strip()
    raise ControlError("grim could not take a picture of the screen: " + why)


# ── keys ────────────────────────────────────────────────────────────────────────
# evdev key codes (linux/input-event-codes.h) of a US keyboard
PLAIN = {}              # character -> (code, needs Shift)
for _codes, _low, _high in ((range(2, 14), "1234567890-=", "!@#$%^&*()_+"), (range(16, 28), "qwertyuiop[]", "QWERTYUIOP{}"),
                            (range(30, 42), "asdfghjkl;'`", 'ASDFGHJKL:"~'), (range(43, 54), "\\zxcvbnm,./", "|ZXCVBNM<>?")):
    for _c, _a, _b in zip(_codes, _low, _high):
        PLAIN[_a], PLAIN[_b] = (_c, False), (_c, True)
PLAIN[" "], PLAIN["\n"], PLAIN["\t"] = (57, False), (28, False), (15, False)

KEYS = {
    "return": 28, "enter": 28, "kp_enter": 96, "escape": 1, "esc": 1, "tab": 15, "backspace": 14, "space": 57,
    "delete": 111, "del": 111, "insert": 110, "home": 102, "end": 107, "page_up": 104, "pageup": 104, "pgup": 104,
    "prior": 104, "page_down": 109, "pagedown": 109, "pgdn": 109, "next": 109, "up": 103, "down": 108, "left": 105,
    "right": 106, "arrowup": 103, "arrowdown": 108, "arrowleft": 105, "arrowright": 106, "caps_lock": 58,
    "print": 99, "menu": 127, "pause": 119, "f11": 87, "f12": 88,
    "minus": 12, "equal": 13, "plus": 13, "bracketleft": 26, "bracketright": 27, "semicolon": 39, "apostrophe": 40,
    "grave": 41, "backslash": 43, "comma": 51, "period": 52, "slash": 53,
    "xf86audioraisevolume": 115, "xf86audiolowervolume": 114, "xf86audiomute": 113, "xf86audioplay": 164,
    "xf86audiopause": 164, "xf86audionext": 163, "xf86audioprev": 165,
}
KEYS.update(("f%d" % n, 58 + n) for n in range(1, 11))
SHIFTED = {"plus"}      # names of keys that need Shift

MODIFIERS = {}          # name -> (code, bit)
for _names, _v in ((("shift", "shift_l", "shift_r"), (42, 1)), (("ctrl", "control", "control_l", "control_r", "ctrl_l"), (29, 4)),
                   (("alt", "alt_l", "option", "mod1"), (56, 8)), (("super", "super_l", "super_r", "win", "cmd", "meta", "logo", "mod4"), (125, 64))):
    for _n in _names:
        MODIFIERS[_n] = _v

# Spare keys for characters a US keyboard doesn't have: X key codes (evdev's + 8) that carry no symbol
# in the evdev keymap, so a character on one can't set off a media key's shortcut in Hyprland.
SPARE_KEYS = [97, 103, 120, 132, 149, 154, 168, 178, 183, 184, 219, 222]


def parse_keys(text):
    """"ctrl+shift+t" -> ([modifier names], key name) - the key "" when there are only modifiers"""
    text = text.strip()
    if text in ("", "+"):
        return [], text
    parts = [p for p in text.replace("++", "+plus").split("+") if p]
    mods = []
    for i, p in enumerate(parts):
        if p.lower() in MODIFIERS:
            mods.append(p.lower())
        elif i == len(parts) - 1:
            return mods, p
        else:
            raise ControlError("unknown modifier key %r" % p)
    return mods, ""


def combo(text):
    """one spelling for a shortcut, to compare: "Super+SHIFT+Escape" -> "shift+super+escape" """
    mods, key = parse_keys(text)
    names = {42: "shift", 29: "ctrl", 56: "alt", 125: "super"}
    same = {"esc": "escape", "enter": "return", "kp_enter": "return"}
    key = same.get(key.lower(), key.lower())
    return "+".join(sorted({names[MODIFIERS[m][0]] for m in mods}) + ([key] if key else []))


def keymap(extra=()):
    """a US keymap as text, the characters of `extra` ((code, character) pairs) on spare keys"""
    lines = "".join("    replace key <%s> { [ U%04X ] };\n" % (name, ord(ch)) for name, ch in extra)
    names = "".join("    <%s> = %d;\n" % (name, code) for name, code in
                    (("X%03d" % c, c) for c in sorted({int(n[1:]) for n, _ in extra})))
    return ('xkb_keymap {\n'
            '  xkb_keycodes { include "evdev+aliases(qwerty)"\n%s  };\n'
            '  xkb_types { include "complete" };\n'
            '  xkb_compat { include "complete" };\n'
            '  xkb_symbols { include "pc+us+inet(evdev)"\n%s  };\n'
            '};\n' % (names, lines))


# ── Wayland ─────────────────────────────────────────────────────────────────────
class Wayland:
    """a bare Wayland connection: send requests (also with a file), read events"""

    def __init__(self):
        name = os.environ.get("WAYLAND_DISPLAY") or "wayland-0"
        path = name if name.startswith("/") else os.path.join(os.environ.get("XDG_RUNTIME_DIR", "/tmp"), name)
        self.sock = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
        self.sock.connect(path)
        self.buf = b""
        self.last_id = 1                # 1 is wl_display

    def new_id(self):
        self.last_id += 1
        return self.last_id

    def send(self, obj, opcode, *args, fd=None):
        """ints are uint / int / object / new_id / fixed arguments, str are strings, None is no object"""
        body = b""
        for a in args:
            if isinstance(a, str):
                s = a.encode("utf-8") + b"\0"
                body += struct.pack("=I", len(s)) + s + b"\0" * (-len(s) % 4)
            else:
                body += struct.pack("=I", (a or 0) & 0xFFFFFFFF)
        data = struct.pack("=II", obj, (8 + len(body)) << 16 | opcode) + body
        if fd is None:
            self.sock.sendall(data)
        else:
            self.sock.sendmsg([data], [(socket.SOL_SOCKET, socket.SCM_RIGHTS, array.array("i", [fd]))])

    def events(self, seconds):
        """the events that come within `seconds`: (object, opcode, arguments)"""
        deadline = time.monotonic() + seconds
        while True:
            while len(self.buf) >= 8:
                obj, word = struct.unpack_from("=II", self.buf)
                size = word >> 16
                if size < 8:
                    raise OSError("broken message")
                if len(self.buf) < size:
                    break
                body, self.buf = self.buf[8:size], self.buf[size:]
                if obj == 1 and word & 0xFFFF == 0:             # wl_display.error
                    raise OSError("Wayland: " + string_at(body, 8)[0])
                yield obj, word & 0xFFFF, body
            left = deadline - time.monotonic()
            if not select.select([self.sock], [], [], max(0, left))[0]:
                return
            data = self.sock.recv(65536)
            if not data:
                raise OSError("the compositor closed the connection")
            self.buf += data

    def sync(self, seconds=3.0):
        """wait until the compositor has done everything sent so far; the events meanwhile"""
        done = self.new_id()
        self.send(1, 0, done)           # wl_display.sync
        out = []
        for obj, op, body in self.events(seconds):
            if obj == done:
                return out
            out.append((obj, op, body))
        raise OSError("the compositor does not answer")

    def close(self):
        try:
            self.sock.close()
        except OSError:
            pass


def string_at(body, offset):
    n = struct.unpack_from("=I", body, offset)[0]
    return body[offset + 4:offset + 4 + max(0, n - 1)].decode("utf-8", "replace"), offset + 4 + n + (-n % 4)


def now_ms():
    return int(time.monotonic() * 1000) & 0xFFFFFFFF


BUTTONS = {"left": 0x110, "right": 0x111, "middle": 0x112}


class Hands:
    """a pointer and a keyboard on one screen. `stopped()` is asked between all movements: True
    ends what it is doing at once (Interrupted)"""

    class Interrupted(Exception):
        pass

    def __init__(self, screen, stopped=lambda: False):
        self.screen = screen
        self.stopped = stopped
        self.at = None                  # where the pointer is (layout pixels from the screen's corner)
        self.held_keys = []             # key codes that are down
        self.held_buttons = []
        self.mods = 0
        self.extra = ()                 # the characters on the spare keys now
        self.wl = None
        try:
            self._connect()
        except (OSError, struct.error) as e:
            self.close()
            raise ControlError("no mouse and keyboard for the AI: %s" % e)

    def _connect(self):
        wl = self.wl = Wayland()
        registry = wl.new_id()
        wl.send(1, 1, registry)         # wl_display.get_registry
        found = []
        for obj, op, body in wl.sync():
            if obj == registry and op == 0:
                name = struct.unpack_from("=I", body)[0]
                interface, off = string_at(body, 4)
                found.append((interface, name, struct.unpack_from("=I", body, off)[0]))

        def bind(interface, most):
            for i, name, version in found:
                if i == interface:
                    new = wl.new_id()
                    wl.send(registry, 0, name, interface, min(version, most), new)
                    return new, min(version, most)
            return None, 0

        seat, _ = bind("wl_seat", 1)
        pointers, pv = bind("zwlr_virtual_pointer_manager_v1", 2)
        keyboards, _ = bind("zwp_virtual_keyboard_manager_v1", 1)
        if not seat or not pointers or not keyboards:
            raise OSError("this compositor has no virtual pointer / keyboard")

        # the screen's wl_output, by its name ("DP-1")
        outputs = {}
        for i, name, version in found:
            if i == "wl_output" and version >= 4:
                new = wl.new_id()
                wl.send(registry, 0, name, i, 4, new)
                outputs[new] = ""
        for obj, op, body in wl.sync():
            if obj in outputs and op == 4:                      # wl_output.name
                outputs[obj] = string_at(body, 0)[0]
        output = next((o for o, n in outputs.items() if n == self.screen.name), None)

        self.pointer = wl.new_id()
        self.bound = bool(output and pv >= 2)
        if self.bound:
            wl.send(pointers, 2, seat, output, self.pointer)    # create_virtual_pointer_with_output
        else:
            wl.send(pointers, 0, seat, self.pointer)            # create_virtual_pointer
        self.keyboard = wl.new_id()
        wl.send(keyboards, 0, seat, self.keyboard)              # create_virtual_keyboard
        self._keymap(())
        wl.sync()

    def _keymap(self, extra):
        text = keymap(extra).encode("ascii") + b"\0"
        fd = os.memfd_create("keymap", os.MFD_CLOEXEC)
        try:
            os.write(fd, text)
            self.wl.send(self.keyboard, 0, 1, len(text), fd=fd)
        finally:
            os.close(fd)
        self.extra = extra

    def _pause(self, seconds):
        """wait - and read what Wayland says meanwhile, so its messages don't pile up"""
        end = time.monotonic() + seconds
        while True:
            if self.stopped():
                raise Hands.Interrupted()
            left = end - time.monotonic()
            for _ in self.wl.events(max(0, min(left, 0.05))):
                pass
            if left <= 0.05:
                return

    def wait(self, seconds):
        self._pause(seconds)

    # ── pointer ────────────────────────────────────────────────────────────────
    def _put(self, x, y):
        s = self.screen
        if self.bound:
            px, py, w, h = x, y, s.w, s.h
        else:
            # a pointer for the whole layout
            boxes = [(m["x"], m["y"], m["width"] / (m.get("scale") or 1), m["height"] / (m.get("scale") or 1))
                     for m in hypr_json("monitors", [])] or [(s.x, s.y, s.w, s.h)]
            left, top = min(b[0] for b in boxes), min(b[1] for b in boxes)
            w, h = max(b[0] + b[2] for b in boxes) - left, max(b[1] + b[3] for b in boxes) - top
            px, py = s.x + x - left, s.y + y - top
        # (in 1/16 of a pixel: screens with a fractional scale)
        self.wl.send(self.pointer, 1, now_ms(), int(px * 16), int(py * 16), int(w * 16), int(h * 16))
        self.wl.send(self.pointer, 4)                           # frame

    def move(self, x, y, glide=True):
        """the pointer to x, y: a short glide, so you see where it goes"""
        x, y = max(0, min(self.screen.w - 1, x)), max(0, min(self.screen.h - 1, y))
        if glide and self.at and (abs(self.at[0] - x) > 2 or abs(self.at[1] - y) > 2):
            x0, y0 = self.at
            for i in range(1, 12):
                t = i / 12
                t = t * t * (3 - 2 * t)
                self._put(x0 + (x - x0) * t, y0 + (y - y0) * t)
                self._pause(0.009)
        self._put(x, y)
        self.wl.sync()
        # is it there? (should Hyprland map it in another way, it is moved there directly)
        pos = hypr_json("cursorpos", {})
        wx, wy = self.screen.x + x, self.screen.y + y
        if "x" in pos and "y" in pos and (abs(pos["x"] - wx) > 3 or abs(pos["y"] - wy) > 3) and not self.held_buttons:
            hypr("dispatch hl.dsp.cursor.move({ x = %d, y = %d })" % (round(wx), round(wy)))
        self.at = (x, y)
        self._pause(0.03)

    def press(self, button="left"):
        self.wl.send(self.pointer, 2, now_ms(), BUTTONS[button], 1)
        self.wl.send(self.pointer, 4)
        self.held_buttons.append(button)

    def let_go(self, button="left"):
        self.wl.send(self.pointer, 2, now_ms(), BUTTONS[button], 0)
        self.wl.send(self.pointer, 4)
        if button in self.held_buttons:
            self.held_buttons.remove(button)

    def click(self, button="left", times=1, mods=""):
        self.hold(mods)
        for i in range(times):
            self.press(button)
            self._pause(0.035)
            self.let_go(button)
            self._pause(0.06 if i < times - 1 else 0.02)
        self.release_keys()
        self.wl.sync()

    def drag(self, x0, y0, x1, y1, mods=""):
        self.move(x0, y0)
        self.hold(mods)
        self.press()
        self._pause(0.12)
        for i in range(1, 25):
            self._put(x0 + (x1 - x0) * i / 24, y0 + (y1 - y0) * i / 24)
            self._pause(0.012)
        self.at = (x1, y1)
        self._pause(0.12)
        self.let_go()
        self.release_keys()
        self.wl.sync()

    def scroll(self, direction, clicks, mods=""):
        axis = 0 if direction in ("up", "down") else 1
        sign = -1 if direction in ("up", "left") else 1
        self.hold(mods)
        for _ in range(max(0, min(50, int(clicks)))):
            self.wl.send(self.pointer, 5, 0)                                            # axis_source: a wheel
            self.wl.send(self.pointer, 7, now_ms(), axis, sign * 15 * 256, sign)        # axis_discrete: one notch
            self.wl.send(self.pointer, 4)
            self._pause(0.02)
        self.release_keys()
        self.wl.sync()

    # ── keyboard ───────────────────────────────────────────────────────────────
    def _key(self, code, down):
        self.wl.send(self.keyboard, 1, now_ms(), code, 1 if down else 0)
        if down:
            self.held_keys.append(code)
        elif code in self.held_keys:
            self.held_keys.remove(code)

    def _modifiers(self, mask):
        if mask != self.mods:
            self.mods = mask
            self.wl.send(self.keyboard, 2, mask, 0, 0, 0)

    def wake(self):
        """this keyboard is the one in use now: the app gets its keymap first, in peace - else
        the first key could come while it is still busy with that, and get lost"""
        self.wl.send(self.keyboard, 2, self.mods, 0, 0, 0)
        self.wl.sync()
        self._pause(0.1)

    def hold(self, mods):
        """modifier keys down ("ctrl+shift"), until release_keys()"""
        names = [m.lower() for m in (mods.split("+") if isinstance(mods, str) else mods) if m]
        mask = self.mods
        for m in names:
            if m not in MODIFIERS:
                raise ControlError("unknown modifier key %r" % m)
            code, bit = MODIFIERS[m]
            self._key(code, True)
            mask |= bit
            self._modifiers(mask)
        if names:
            self._pause(0.02)

    def release_keys(self):
        for code in reversed(list(self.held_keys)):
            self._key(code, False)
        self._modifiers(0)

    def key(self, text, repeat=1, seconds=0):
        """a key or a shortcut: "Return", "ctrl+s", "super+2" """
        mods, name = parse_keys(text)
        code = shift = None
        if name:
            low = name.lower()
            if len(name) == 1 and name in PLAIN:
                code, shift = PLAIN[name]
                if name.isalpha() and mods:
                    code, shift = PLAIN[low][0], False          # "ctrl+S" means Ctrl + S, not Ctrl + Shift + S
            elif low in KEYS:
                code, shift = KEYS[low], low in SHIFTED
            elif len(name) == 1:
                for _ in range(repeat):
                    self.type(name)
                return
            else:
                raise ControlError("unknown key %r" % name)
        if shift:
            mods = mods + ["shift"]
        self.wake()
        self.hold(mods)
        for _ in range(max(1, min(100, repeat))):
            if code is not None:
                self._key(code, True)
            self._pause(seconds if seconds else 0.02)
            if code is not None:
                self._key(code, False)
            self._pause(0.02)
        self.release_keys()
        self.wl.sync()

    def type(self, text):
        text = text.replace("\r\n", "\n").replace("\r", "\n")
        # in pieces that need no more odd characters than there are spare keys
        pieces, piece, odd = [], "", []
        for ch in text:
            if ch not in PLAIN and ch not in odd:
                if len(odd) == len(SPARE_KEYS):
                    pieces.append((piece, odd))
                    piece, odd = "", []
                odd.append(ch)
            piece += ch
        pieces.append((piece, odd))
        self.wake()
        for piece, odd in pieces:
            where = {}
            if odd:
                extra = tuple(("X%03d" % code, ch) for code, ch in zip(SPARE_KEYS, odd))
                self._keymap(extra)
                self.wl.sync()
                self._pause(0.05)
                where = {ch: code - 8 for code, ch in zip(SPARE_KEYS, odd)}
            for ch in piece:
                code, shift = (where[ch], False) if ch in where else PLAIN[ch]
                self._modifiers(1 if shift else 0)
                self._key(code, True)
                self._pause(0.004)
                self._key(code, False)
                self._pause(0.004)
            self._modifiers(0)
            self.wl.sync()
        if self.extra:
            self._pause(0.1)
            self._keymap(())
            self.wl.sync()

    def release(self):
        """let go of everything - also in the middle of something"""
        try:
            for button in list(self.held_buttons):
                self.let_go(button)
            self.release_keys()
            self.wl.sync(0.5)
        except (OSError, AttributeError, struct.error):
            pass

    def close(self):
        if self.wl:
            self.release()
            self.wl.close()
            self.wl = None


def main():
    a = sys.argv[1:]
    try:
        screen = Screen()
        if a[:1] == ["shot"] and len(a) == 2:
            kind, w, h, data = take_picture(screen, 1440)
            with open(a[1], "wb") as f:
                f.write(data)
            print(kind, w, h, len(data))
            return 0
        hands = Hands(screen)
        try:
            if a[:1] in (["move"], ["click"]) and len(a) == 3:
                hands.move(float(a[1]), float(a[2]))
                if a[0] == "click":
                    hands.click()
            elif a[:1] == ["type"] and len(a) == 2:
                hands.type(a[1])
            elif a[:1] == ["key"] and len(a) == 2:
                hands.key(a[1])
            elif a[:1] == ["scroll"] and len(a) == 3:
                hands.scroll(a[1], int(a[2]))
            else:
                print("usage: control.py shot FILE | move X Y | click X Y | type TEXT | key KEYS | scroll up|down N", file=sys.stderr)
                return 2
            hands.wait(0.4)
        finally:
            hands.close()
    except ControlError as e:
        print(e, file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
