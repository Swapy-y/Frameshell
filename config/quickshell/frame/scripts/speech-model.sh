#!/usr/bin/env bash
# speech-model.sh [NAME] - downloads a Whisper model for speech to text (SUPER + Backspace,
# services/Speech.qml) from whisper.cpp's page on Hugging Face into
#   ~/.local/share/frameshell/whisper/ggml-NAME.bin
# and checks it against the SHA-1 whisper.cpp publishes for it (models/README.md there).
#
#   speech-model.sh                         the shell's default: large-v3-turbo-q5_0 (547 MB)
#   speech-model.sh small                   another one (then set speechModel in Config.qml)
#   speech-model.sh --list                  the models, with their size
#   speech-model.sh --check [NAME]          only say whether it is there (exit 0 / 1)
#
# Which one: the ".en" models know only English (a little better at it); the others ~100
# languages (Config.qml: speechLanguage). Bigger is more accurate and slower - with a GPU
# (whisper.cpp's Vulkan backend, the ggml-vulkan package) large-v3-turbo is quick; on the
# CPU alone small or base are the better fit.
set -uo pipefail

DEFAULT="large-v3-turbo-q5_0"
DIR="${XDG_DATA_HOME:-$HOME/.local/share}/frameshell/whisper"
SRC="${FRAMESHELL_WHISPER_SRC:-https://huggingface.co/ggerganov/whisper.cpp/resolve/main}"

# name  size  sha1 (whisper.cpp's models/README.md)
MODELS="tiny 75MB bd577a113a864445d4c299885e0cb97d4ba92b5f
tiny.en 75MB c78c86eb1a8faa21b369bcd33207cc90d64ae9df
base 142MB 465707469ff3a37a2b9b8d8f89f2f99de7299dac
base.en 142MB 137c40403d78fd54d454da0f9bd998f78703390c
small 466MB 55356645c2b361a969dfd0ef2c5a50d530afd8d5
small.en 466MB db8a495a91d927739e50b3fc1cc4c6b8f6c2d022
medium 1.5GB fd9727b6e1217c2f614f9b698455c4ffd82463b4
medium.en 1.5GB 8c30f0e44ce9560643ebd10bbe50cd20eafd3723
large-v3 2.9GB ad82bf6a9043ceed055076d0fd39f5f186ff8062
large-v3-q5_0 1.1GB e6e2ed78495d403bef4b7cff42ef4aaadcfea8de
large-v3-turbo 1.5GB 4af2b29d7ec73d781377bfd1758ca957a807e941
large-v3-turbo-q5_0 547MB e050f7970618a659205450ad97eb95a18d69c9ee"

field() { # field <name> <column>
    awk -v n="$1" -v c="$2" '$1 == n { print $c }' <<<"$MODELS"
}

check_only=0
case "${1:-}" in
--list | -l)
    printf '%s\n' "$MODELS" | awk '{ printf "  %-22s %s\n", $1, $2 }'
    exit 0
    ;;
--check)
    check_only=1
    shift
    ;;
-h | --help)
    sed -n '2,17p' "$0" | sed 's/^# \{0,1\}//'
    exit 0
    ;;
esac

name="${1:-$DEFAULT}"
name="${name#ggml-}"
name="${name%.bin}"
sha="$(field "$name" 3)"
size="$(field "$name" 2)"
if [[ -z $sha ]]; then
    echo "Unknown model '$name'. These are known:" >&2
    printf '%s\n' "$MODELS" | awk '{ printf "  %-22s %s\n", $1, $2 }' >&2
    exit 2
fi
file="$DIR/ggml-$name.bin"

if [[ -s $file ]]; then
    echo "The speech model is there: $file"
    exit 0
fi
if ((check_only)); then
    echo "The speech model is missing: $file"
    exit 1
fi

command -v curl >/dev/null 2>&1 || { echo "curl is needed to download the model." >&2; exit 1; }
mkdir -p "$DIR" || exit 1
part="$file.part"
echo "Downloading the Whisper model $name ($size) to $DIR ..."
# -C -: an interrupted download goes on where it stopped
if ! curl -fL --retry 3 --retry-delay 2 -C - --progress-bar -o "$part" "$SRC/ggml-$name.bin"; then
    echo "The download failed (offline?). Run this again to continue it: $0 $name" >&2
    exit 1
fi
# a ggml model starts with "lmgg" (not an error page), and is the file whisper.cpp published
if [[ "$(head -c 4 "$part" 2>/dev/null)" != "lmgg" ]]; then
    echo "That is not a Whisper model - removed it." >&2
    rm -f "$part"
    exit 1
fi
if command -v sha1sum >/dev/null 2>&1; then
    got="$(sha1sum "$part" | cut -d' ' -f1)"
    if [[ $got != "$sha" ]]; then
        echo "The model's checksum is wrong ($got, expected $sha) - removed it; run this again." >&2
        rm -f "$part"
        exit 1
    fi
fi
mv -f "$part" "$file" || exit 1
echo "Done: $file"
