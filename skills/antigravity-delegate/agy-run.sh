#!/usr/bin/env bash
# Run one Antigravity CLI (agy) task headlessly and print only the response.
set -euo pipefail

AGY="${AGY_BIN:-$HOME/.local/bin/agy}"
MODEL="gemini-4-hydrogen-xhigh"
MODE="plan"
DIR="$PWD"
TIMEOUT=900
PROMPT_FILE=""

usage() {
  cat >&2 <<'EOF'
Usage:
  agy-run.sh --prompt-file FILE [--dir DIR] [--model MODEL] [--mode plan|accept-edits] [--timeout SECONDS]
  agy-run.sh --usage      # remaining Antigravity quota
  agy-run.sh --models     # available model ids
Defaults: --model gemini-4-hydrogen-xhigh --mode plan (read-only) --timeout 900
EOF
  exit 2
}

strip() { sed -E 's/\x1b\[[0-9;?]*[a-zA-Z]//g' | tr -d '\r' | sed -E '1s/^\^D//'; }

# agy drops or hangs on stdout without a TTY (google-antigravity/antigravity-cli#76, #318),
# so every call runs inside a pseudo-terminal with stdin closed.
run_tty() { script -q /dev/null "$@" < /dev/null 2>&1 | strip; }

[ -x "$AGY" ] || { echo "agy not found at $AGY (install: https://antigravity.google/docs/getting-started)" >&2; exit 1; }

while [ $# -gt 0 ]; do
  case "$1" in
    --usage)       run_tty "$AGY" usage | grep -E "Limit"; exit 0 ;;
    --models)      run_tty "$AGY" models | grep -v Fetching; exit 0 ;;
    --prompt-file) PROMPT_FILE="$2"; shift 2 ;;
    --dir)         DIR="$2"; shift 2 ;;
    --model)       MODEL="$2"; shift 2 ;;
    --mode)        MODE="$2"; shift 2 ;;
    --timeout)     TIMEOUT="$2"; shift 2 ;;
    *)             usage ;;
  esac
done

[ -n "$PROMPT_FILE" ] && [ -f "$PROMPT_FILE" ] || usage
case "$MODE" in plan|accept-edits) ;; *) echo "mode must be plan or accept-edits" >&2; exit 2 ;; esac

cd "$DIR"
run_tty timeout "$TIMEOUT" "$AGY" -p "$(cat "$PROMPT_FILE")" --model "$MODEL" --mode "$MODE"
