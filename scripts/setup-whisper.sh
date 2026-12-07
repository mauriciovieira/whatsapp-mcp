#!/usr/bin/env bash
# Voice-note transcription for whatsapp-mcp on macOS: installs whisper.cpp from Homebrew,
# downloads a pinned model checked by sha256 and starts whisper-server where WHISPER_URL
# expects it. Idempotent: rerun it after a reboot to start the server again.
set -euo pipefail

WHISPER_CPP_VERSION=1.9.6 # tested with; Homebrew cannot pin a version, so another one only warns
MODEL_FILE=ggml-large-v3-turbo.bin
MODEL_REV=5359861c739e955e79d9a303bcbc70fb988958b1 # commit of huggingface.co/ggerganov/whisper.cpp
MODEL_SHA256=1fc70f774d38eb169993ac391eea357ef47c88757ef72ee5943879b7e8e2bc69 # 1624555275 bytes

MODEL_DIR=${WHISPER_MODEL_DIR:-$HOME/models}
HOST=${WHISPER_HOST:-127.0.0.1}
PORT=${WHISPER_PORT:-8081}       # 8080 is the whatsapp-mcp REST API
LANGUAGE=${WHISPER_LANGUAGE:-pt} # whatsapp-mcp sends no language and whisper-server defaults to en
LOG=${WHISPER_LOG:-$HOME/Library/Logs/whisper-server.log}

model=$MODEL_DIR/$MODEL_FILE
url=http://$HOST:$PORT

step() { printf '\n==> %s\n' "$*"; }
sha256() { shasum -a 256 "$1" | cut -d' ' -f1; }
up() { curl -sf -o /dev/null "$url/"; }

step "whisper.cpp"
command -v brew >/dev/null || { echo "Homebrew is required: https://brew.sh" >&2; exit 1; }
brew list --versions whisper.cpp >/dev/null || brew install whisper.cpp
installed=$(brew list --versions whisper.cpp | awk '{print $2}')
echo "whisper.cpp $installed"
[ "$installed" = "$WHISPER_CPP_VERSION" ] ||
  echo "warning: tested with whisper.cpp $WHISPER_CPP_VERSION" >&2

step "model $model"
mkdir -p "$MODEL_DIR"
if [ -f "$model" ] && [ "$(sha256 "$model")" = "$MODEL_SHA256" ]; then
  echo "present, sha256 ok"
else
  curl -fL --retry 3 -o "$model.part" \
    "https://huggingface.co/ggerganov/whisper.cpp/resolve/$MODEL_REV/$MODEL_FILE"
  got=$(sha256 "$model.part")
  if [ "$got" != "$MODEL_SHA256" ]; then
    rm -f "$model.part"
    echo "sha256 mismatch: expected $MODEL_SHA256, got $got" >&2
    exit 1
  fi
  mv "$model.part" "$model"
fi

step "whisper-server on $url (language $LANGUAGE)"
if pgrep -f "whisper-server .*--port $PORT( |$)" >/dev/null; then
  echo "already running; stop it (pkill whisper-server) to restart with other settings"
elif lsof -nP -iTCP:"$PORT" -sTCP:LISTEN >/dev/null; then
  echo "port $PORT is taken by another process:" >&2
  lsof -nP -iTCP:"$PORT" -sTCP:LISTEN >&2
  exit 1
else
  mkdir -p "$(dirname "$LOG")"
  nohup whisper-server -m "$model" -l "$LANGUAGE" --host "$HOST" --port "$PORT" \
    </dev/null >>"$LOG" 2>&1 &
  pid=$!
  for _ in $(seq 120); do
    up && break
    kill -0 "$pid" 2>/dev/null || break
    sleep 1
  done
fi
up || { echo "whisper-server did not come up, see $LOG" >&2; exit 1; }
echo "up, log in $LOG"

step "test transcription"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
# Same request whatsapp-mcp sends (src/transcribe.rs): a wav file, JSON back, no language.
if say -v Luciana -o "$tmp/test.wav" --file-format=WAVE --data-format=LEI16@16000 \
  "Olá, este é um teste de transcrição de áudio do WhatsApp."; then
  curl -fsS "$url/inference" -F "file=@$tmp/test.wav" -F response_format=json
  echo
else
  echo "skipped: needs the macOS voice Luciana (System Settings > Accessibility > Spoken Content)"
fi

printf '\nStart whatsapp-mcp with WHISPER_URL=%s\n' "$url"
