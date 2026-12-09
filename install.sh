#!/usr/bin/env bash
set -euo pipefail

REPO="$(cd "$(dirname "$0")" && pwd -P)"
SNIPPET="$REPO/claude-md-snippet.md"
ADD_CLAUDE_MD=0
FORCE=0

HELP="https://github.com/kerem-sahin/second-quota#"
die() { printf 'error: %s\n  help: %s%s\n' "$2" "$HELP" "$1" >&2; exit 1; }

usage() {
  echo "Usage: ./install.sh [--add-claude-md] [--force]" >&2
  exit 2
}

while [ $# -gt 0 ]; do
  case "$1" in
    --add-claude-md) ADD_CLAUDE_MD=1; shift ;;
    --force)         FORCE=1; shift ;;
    *)               usage ;;
  esac
done

AGY=""
if [ -n "${AGY_BIN:-}" ]; then
  if [ -f "$AGY_BIN" ] && [ -x "$AGY_BIN" ]; then
    AGY="$AGY_BIN"
  fi
elif [ -f "$HOME/.local/bin/agy" ] && [ -x "$HOME/.local/bin/agy" ]; then
  AGY="$HOME/.local/bin/agy"
else
  FOUND="$(command -v agy 2>/dev/null || true)"
  if [ -n "$FOUND" ] && [ -f "$FOUND" ] && [ -x "$FOUND" ]; then
    AGY="$FOUND"
  fi
fi

if [ -z "$AGY" ]; then
  die agy-not-found "agy not found"
fi
echo "ok: agy at $AGY"
if [ "$AGY" != "$HOME/.local/bin/agy" ]; then
  echo "warn: agy-run.sh defaults to ~/.local/bin/agy; export AGY_BIN=$AGY"
fi

RUNNER="$REPO/skills/antigravity-delegate/agy-run.sh"
export AGY_BIN="$AGY"
USAGE_RC=0
if [ -x "$RUNNER" ]; then
  USAGE_OUT="$("$RUNNER" --usage 2>/dev/null)" || USAGE_RC=$?
else
  USAGE_OUT="$(bash "$RUNNER" --usage 2>/dev/null)" || USAGE_RC=$?
fi
SIGNED_IN=0
if [ "$USAGE_RC" -eq 0 ]; then
  case "$USAGE_OUT" in
    *Limit*) SIGNED_IN=1 ;;
  esac
fi
if [ "$SIGNED_IN" -eq 1 ]; then
  echo "ok: agy signed in"
else
  echo 'warn: agy did not report quota; run `agy` once and sign in'
  echo "  help: ${HELP}agy-not-signed-in"
fi

chmod +x "$RUNNER"
echo "ok: chmod +x skills/antigravity-delegate/agy-run.sh"

TARGET="$HOME/.claude/skills/antigravity-delegate"
SOURCE="$REPO/skills/antigravity-delegate"
mkdir -p "$HOME/.claude/skills"
# Check both -L and -e so broken symlinks are caught too.
if [ -L "$TARGET" ] && [ "$(cd "$TARGET" 2>/dev/null && pwd -P)" = "$SOURCE" ]; then
  echo "ok: already linked"
elif [ -L "$TARGET" ] || [ -e "$TARGET" ]; then
  if [ "$FORCE" -eq 1 ]; then
    BAK="$TARGET.bak.$(date +%Y%m%d%H%M%S)"
    mv "$TARGET" "$BAK"
    ln -s "$SOURCE" "$TARGET"
    echo "ok: linked $TARGET (backed up previous to $BAK)"
  else
    die skill-folder-already-exists "$TARGET already exists (use --force to back up and replace)"
  fi
else
  ln -s "$SOURCE" "$TARGET"
  echo "ok: linked $TARGET -> $SOURCE"
fi

CLAUDE_MD="$HOME/.claude/CLAUDE.md"
if [ "$ADD_CLAUDE_MD" -eq 1 ]; then
  MARKER="$(head -n 1 "$SNIPPET")"
  if [ -f "$CLAUDE_MD" ] && grep -Fq "$MARKER" "$CLAUDE_MD"; then
    echo "ok: CLAUDE.md already has the snippet"
  else
    mkdir -p "$HOME/.claude"
    if [ -s "$CLAUDE_MD" ]; then
      if [ -n "$(tail -c 1 "$CLAUDE_MD")" ]; then
        printf '\n' >> "$CLAUDE_MD"
      fi
      printf '\n' >> "$CLAUDE_MD"
    fi
    cat "$SNIPPET" >> "$CLAUDE_MD"
    echo "ok: added snippet to $CLAUDE_MD"
  fi
else
  echo "Optional: ./install.sh --add-claude-md adds this to ~/.claude/CLAUDE.md:"
  cat "$SNIPPET"
fi

if [ -f "$CLAUDE_MD" ] && grep -Eiq 'subagent|sub-agent|haiku|sonnet|opus|delegat' "$CLAUDE_MD"; then
  echo "note: your CLAUDE.md already has delegation or model rules that may overlap with agy's."
  echo '      In Claude Code, ask: "Review my CLAUDE.md for second-quota". Claude proposes one merged routing table and changes nothing without your OK.'
fi

echo "Done. Check the setup with: ~/.claude/skills/antigravity-delegate/agy-run.sh --doctor"
