#!/bin/bash
#
# Installs the rhasspy/piper TTS binary and a set of voices.
#
# Required packages:
#   sudo apt install wget tar sox

set -e

VOICE_DIR="/usr/share/piper-voices"
TEST_DIR=$(pwd .)
BASE_URL="https://huggingface.co/rhasspy/piper-voices/resolve/main"

PIPER_DIR="/opt/piper-tts"
PIPER_BIN="$PIPER_DIR/piper/piper"
PIPER_RELEASE_URL="https://github.com/rhasspy/piper/releases/download/2023.11.14-2/piper_linux_x86_64.tar.gz"

sudo mkdir -p "$VOICE_DIR"
mkdir -p "$TEST_DIR"

install_piper() {
    if [ -x "$PIPER_BIN" ]; then
        echo "Skipping piper TTS install (already at $PIPER_BIN)"
        return
    fi
    echo "Installing piper TTS to $PIPER_DIR..."
    sudo mkdir -p "$PIPER_DIR"
    wget -q "$PIPER_RELEASE_URL" -O /tmp/piper.tar.gz
    sudo tar -xzf /tmp/piper.tar.gz -C "$PIPER_DIR"
    rm /tmp/piper.tar.gz
    echo "Installed: $PIPER_BIN"
}

download_voice() {
    LANG="$1"     # e.g. nl_NL
    VOICE="$2"    # e.g. pim
    QUALITY="$3"  # x_low | low | medium | high

    SHORT_LANG="${LANG%_*}"
    NAME="${LANG}-${VOICE}-${QUALITY}"
    URL="$BASE_URL/$SHORT_LANG/$LANG/$VOICE/$QUALITY/$NAME"
    TARGET="$VOICE_DIR/$NAME"

    if [ -f "$TARGET/$NAME.onnx" ] && [ -f "$TARGET/$NAME.onnx.json" ]; then
        echo "Skipping $NAME (already installed at $TARGET)"
        return
    fi

    sudo mkdir -p "$TARGET"

    echo "Downloading $NAME..."
    wget -q "$URL.onnx"      -O /tmp/model.onnx
    wget -q "$URL.onnx.json" -O /tmp/model.onnx.json

    sudo mv /tmp/model.onnx      "$TARGET/$NAME.onnx"
    sudo mv /tmp/model.onnx.json "$TARGET/$NAME.onnx.json"

    echo "Installed: $TARGET"
}

test_voice() {
    NAME="$1"
    TEXT="$2"
    LENGTH_SCALE="$3"

    MODEL="$VOICE_DIR/$NAME/$NAME.onnx"
    OUT_RAW="$TEST_DIR/${NAME}.wav"
    OUT_ULAW="$TEST_DIR/${NAME}_mulaw.wav"

    echo "Generating test audio for $NAME..."
    echo "$TEXT" | "$PIPER_BIN" --model "$MODEL" --output_file "$OUT_RAW" --length_scale "$LENGTH_SCALE"

    sox "$OUT_RAW" -r 8000 -c 1 -e mu-law "$OUT_ULAW" highpass 300 lowpass 3400

    echo "Created:"
    echo " - $OUT_RAW"
    echo " - $OUT_ULAW"
}

install_piper

# Dutch (no high-quality voices available)
download_voice "nl_NL" "alex"     "medium"

# English US
download_voice "en_US" "lessac"       "high"

# German
download_voice "de_DE" "thorsten"           "high"

echo "All voices installed."

echo "=== Generating test audio ==="

NL_TEXT="Welkom bij ons telefoonsysteem. Dit is een test van de piper TTS stemmen. Ik ben een computerstem, maar ik probeer zo natuurlijk mogelijk te klinken. Bedankt voor het luisteren naar deze test van de piper TTS stemmen. Ik hoop dat je het leuk vond!"
EN_TEXT="Welcome to our phone system. This is a test of the piper TTS voices. I am a computer voice, but I try to sound as natural as possible. Thank you for listening to this test of the piper TTS voices. I hope you enjoyed it!"
DE_TEXT="Willkommen in unserem Telefonsystem. Dies ist ein Test der piper TTS Stimmen. Ich bin eine Computerstimme, aber ich versuche so natürlich wie möglich zu klingen. Vielen Dank, dass Sie sich diesen Test der piper TTS Stimmen angehört haben. Ich hoffe, es hat Ihnen gefallen!"

test_voice "nl_NL-alex-medium"               "$NL_TEXT" "1.2"

test_voice "en_US-lessac-high"               "$EN_TEXT" "1.0"

test_voice "de_DE-thorsten-high"             "$DE_TEXT" "1.0"

echo "=== All voices installed and tested ==="
echo "Output WAV files are in: $TEST_DIR"
