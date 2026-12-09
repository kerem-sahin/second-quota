#!/usr/bin/env bash
# Run one Antigravity CLI (agy) task headlessly and print only the response.
set -euo pipefail

AGY="${AGY_BIN:-$HOME/.local/bin/agy}"
MODEL="gemini-4-hydrogen-xhigh"
MODE="plan"
DIR="$PWD"
TIMEOUT=900
PROMPT_FILE=""
WORKTREE=0
DO_APPLY=0
APPLY_PATCH=""
LOG="${AGY_RUN_LOG:-$HOME/.local/state/agy-run/runs.tsv}"
PATCH_DIR="${AGY_RUN_PATCHES:-$HOME/.local/state/agy-run/patches}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
HELP="https://github.com/kerem-sahin/second-quota#"
LOW_QUOTA=10
MEDIA_ROOT="${AGY_RUN_MEDIA:-$HOME/.local/state/agy-run/media}"
CHUNK=120

# die ANCHOR MESSAGE [EXIT]: print an error with a link to its README troubleshooting entry.
die() { printf 'error: %s\n  help: %s%s\n' "$2" "$HELP" "$1" >&2; exit "${3:-1}"; }
hint() { printf 'warn: %s\n  help: %s%s\n' "$2" "$HELP" "$1" >&2; }

usage() {
  cat >&2 <<'EOF'
Usage:
  agy-run.sh --prompt-file FILE [--dir DIR] [--model MODEL] [--mode plan|accept-edits] [--timeout SECONDS] [--worktree]
             --worktree                 # edit isolated git worktree, save patch (requires accept-edits)
  agy-run.sh --apply PATCH [--dir DIR]  # apply a saved patch unstaged
  agy-run.sh --log                      # summarize run log
  agy-run.sh --usage                    # remaining Antigravity quota
  agy-run.sh --models                   # available model ids
  agy-run.sh --doctor                   # setup check to paste into a bug report
  agy-run.sh --prep-media FILE [--chunk SECONDS]  # audio/video -> small timed pieces for agy (needs ffmpeg)
Defaults: --model gemini-4-hydrogen-xhigh --mode plan (read-only) --timeout 900
EOF
  exit 2
}

need_agy() {
  [ -x "$AGY" ] || die agy-not-found "agy not found at $AGY"
}

strip() { sed -E 's/\x1b\[[0-9;?]*[a-zA-Z]//g' | tr -d '\r' | sed -E '1s/^\^D//'; }

# agy drops or hangs on stdout without a TTY (google-antigravity/antigravity-cli#76, #318),
# so every call runs inside a pseudo-terminal with stdin closed.
run_tty() { script -q /dev/null "$@" < /dev/null 2>&1 | strip; }

# "weekly/5h" remaining percent for one quota row group: quota_of Gemini | quota_of Claude
quota_of() {
  printf '%s\n' "$1" | awk -v g="$2" '
    function pct(   i) { for (i = 1; i <= NF; i++) if ($i ~ /^[0-9]+%$/) return $i; return "" }
    $1 == g && /Weekly/ {w=pct()} $1 == g && /Five Hour/ {f=pct()} END {print w"/"f}'
}

# Replace home folder, user name and e-mail addresses so the output can be posted publicly.
redact() {
  local u="${USER:-$(id -un)}" e=()
  # A very short user name would also match inside ordinary words, so it is only replaced from 3 letters up.
  [ ${#u} -ge 3 ] && e=(-e "s#(^|[^[:alnum:]])$u([^[:alnum:]]|\$)#\\1<user>\\2#g")
  sed -E -e "s#$HOME#~#g" "${e[@]}" -e 's#[[:alnum:]._%+-]+@[[:alnum:].-]+\.[[:alpha:]]{2,}#<email>#g'
}

# Audio/video for agy: it refuses files over 100 MB and its timestamps drift on long recordings,
# so cut the file into small pieces whose names carry their start second (parca-0480s.m4a = 08:00).
prep_media() {
  local src="$1" dur stem out s name is_video
  command -v ffmpeg >/dev/null && command -v ffprobe >/dev/null || die ffmpeg-not-found "ffmpeg not found"
  [ -f "$src" ] || { echo "error: no such file: $src" >&2; exit 1; }
  case "$CHUNK" in ''|*[!0-9]*) echo "error: --chunk must be a number of seconds" >&2; exit 2 ;; esac
  [ "$CHUNK" -ge 10 ] || { echo "error: --chunk must be at least 10 seconds" >&2; exit 2; }
  dur="$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$src" 2>/dev/null | awk '{d = int($1); if ($1 > d) d++; print d}')"
  [ -n "$dur" ] || die audio-or-video-fails "ffmpeg cannot read $src"
  is_video=0
  ffprobe -v error -select_streams v:0 -show_entries stream=codec_type -of csv=p=0 "$src" 2>/dev/null | grep -q video && is_video=1
  # Still images inside audio files (cover art) are not video.
  case "$(printf '%s' "${src##*.}" | tr '[:upper:]' '[:lower:]')" in mp3|m4a|wav|aac|flac|ogg|opus|aiff|aif) is_video=0 ;; esac
  mkdir -p -- "$MEDIA_ROOT"
  find "$MEDIA_ROOT" -mindepth 1 -maxdepth 1 -type d -mtime +7 -exec rm -rf -- {} + 2>/dev/null || true
  stem="$(basename "$src")"; stem="${stem%.*}"
  out="$(mktemp -d "$MEDIA_ROOT/$(date '+%Y%m%d-%H%M%S')-${stem//[^[:alnum:]_-]/_}.XXXX")"
  s=0
  while [ "$s" -le "$dur" ]; do
    [ "$s" -lt "$dur" ] || [ "$s" -eq 0 ] || break
    if [ "$is_video" -eq 1 ]; then
      name="$(printf 'parca-%04ds.mp4' "$s")"
      ffmpeg -loglevel error -nostdin -ss "$s" -t "$CHUNK" -i "$src" -vf "scale=-2:'min(720,ih)'" \
        -c:v libx264 -preset veryfast -crf 28 -c:a aac -b:a 64k -ac 1 "$out/$name" || die audio-or-video-fails "ffmpeg failed on $src"
    else
      name="$(printf 'parca-%04ds.m4a' "$s")"
      ffmpeg -loglevel error -nostdin -ss "$s" -t "$CHUNK" -i "$src" -vn -c:a aac -b:a 64k -ac 1 "$out/$name" || die audio-or-video-fails "ffmpeg failed on $src"
    fi
    s=$((s + CHUNK))
  done
  printf 'media: %s\n' "$out"
  printf 'pieces: %s x up to %ss, %s, %ss in total; a piece named parca-0480s starts at 08:00\n' \
    "$(find "$out" -type f | wc -l | tr -d ' ')" "$CHUNK" "$([ "$is_video" -eq 1 ] && echo video || echo audio)" "$dur"
  ls -1 "$out"
}

doctor() {
  local v usage_out gem cg models snippet marker skill claude_md runs repo_rev
  echo "second-quota doctor"
  repo_rev="$(git -C "$SCRIPT_DIR" rev-parse --short HEAD 2>/dev/null || echo "not a git checkout")"
  printf '%-18s %s (%s)\n' "agy-run.sh" "$SCRIPT_DIR/agy-run.sh" "$repo_rev"
  printf '%-18s %s, bash %s\n' "system" "$(uname -srm)" "${BASH_VERSION%%(*}"
  if [ ! -x "$AGY" ]; then
    printf '%-18s %s\n' "agy" "NOT FOUND at $AGY (see #agy-not-found)"
  else
    v="$("$AGY" --version 2>/dev/null | head -n 1)"
    printf '%-18s %s, version %s\n' "agy" "$AGY" "${v:-unknown}"
    usage_out="$(run_tty "$AGY" usage | grep -E 'Limit' || true)"
    gem="$(quota_of "$usage_out" Gemini)"
    cg="$(quota_of "$usage_out" Claude)"
    if [ "$gem" = "/" ] && [ "$cg" = "/" ]; then
      printf '%-18s %s\n' "signed in" "NO, agy reported no quota (see #agy-not-signed-in)"
    else
      printf '%-18s %s\n' "signed in" "yes"
      printf '%-18s weekly %s, 5-hour %s\n' "gemini quota" "${gem%/*}" "${gem#*/}"
      printf '%-18s weekly %s, 5-hour %s\n' "claude/gpt quota" "${cg%/*}" "${cg#*/}"
    fi
    models="$(run_tty "$AGY" models | awk '{print $1}')"
    for m in gemini-4-hydrogen-xhigh gemini-4-hydrogen-medium; do
      if printf '%s\n' "$models" | grep -qx "$m"; then
        printf '%-18s %s available\n' "model" "$m"
      else
        printf '%-18s %s MISSING (see #unknown-model)\n' "model" "$m"
      fi
    done
  fi
  if command -v ffmpeg >/dev/null; then
    printf '%-18s %s\n' "ffmpeg" "$(ffmpeg -version 2>/dev/null | head -n 1 | awk '{print $3}') (for --prep-media)"
  else
    printf '%-18s %s\n' "ffmpeg" "not found; only needed for audio/video (see #ffmpeg-not-found)"
  fi
  skill="$HOME/.claude/skills/antigravity-delegate"
  if [ -L "$skill" ]; then
    printf '%-18s %s -> %s\n' "skill" "$skill" "$(readlink "$skill")"
  elif [ -d "$skill" ]; then
    printf '%-18s %s (copied folder, not a link)\n' "skill" "$skill"
  else
    printf '%-18s %s\n' "skill" "NOT INSTALLED at $skill"
  fi
  claude_md="$HOME/.claude/CLAUDE.md"
  snippet="$SCRIPT_DIR/../../claude-md-snippet.md"
  marker="$(head -n 1 "$snippet" 2>/dev/null || echo '## Antigravity (agy) = second quota')"
  if [ -f "$claude_md" ] && grep -Fq "$marker" "$claude_md"; then
    printf '%-18s %s\n' "CLAUDE.md rules" "present"
  elif [ -f "$claude_md" ] && grep -Eq 'antigravity-delegate|agy' "$claude_md"; then
    printf '%-18s %s\n' "CLAUDE.md rules" "own wording (mentions agy)"
  else
    printf '%-18s %s\n' "CLAUDE.md rules" "missing (optional: ./install.sh --add-claude-md)"
  fi
  runs=0
  [ -s "$LOG" ] && runs=$(awk -F'\t' '$1 != "start" && NF > 0' "$LOG" | wc -l | tr -d ' ')
  printf '%-18s %s runs logged, last exit codes: %s\n' "run log" "$runs" \
    "$( [ -s "$LOG" ] && awk -F'\t' '$1 != "start" && NF > 0 {print $3}' "$LOG" | tail -n 5 | paste -sd ' ' - || echo none)"
}

show_log() {
  if [ ! -s "$LOG" ]; then
    printf 'no runs logged yet (%s)\n' "$LOG"
    return 0
  fi
  awk -F'\t' -v log_path="$LOG" '
    function weekly(v,   a) {
      if (v == "" || v == "?") return ""
      split(v, a, "/")
      return (a[1] == "" || a[1] == "?") ? "" : a[1]
    }
    BEGIN { w = 5 }
    $1 == "start" || NF == 0 { next }
    {
      m = $4
      if (!(m in runs)) {
        models[++n] = m
        if (length(m) > w) w = length(m)
      }
      runs[m]++
      sec[m] += $2
      tot_runs++
      tot_sec += $2
      if (($3 + 0) != 0) { fail[m]++; tot_fail++ }
      if (first == "") first = $1
      last = $1
      if (qb == "") qb = weekly($8)
      wa = weekly($9)
      if (wa != "") qa = wa
    }
    END {
      if (tot_runs == 0) {
        printf "no runs logged yet (%s)\n", log_path
        exit
      }
      printf "%-*s  %5s  %7s  %6s\n", w, "model", "runs", "min", "failed"
      for (i = 1; i <= n; i++) {
        m = models[i]
        printf "%-*s  %5d  %7.1f  %6d\n", w, m, runs[m], sec[m] / 60, fail[m] + 0
      }
      printf "%-*s  %5d  %7.1f  %6d  %s .. %s\n", w, "total", tot_runs, tot_sec / 60, tot_fail + 0, first, last
      if (qb != "" && qa != "") printf "gemini weekly: %s -> %s\n", qb, qa
      else if (qb != "") printf "gemini weekly: %s\n", qb
      else if (qa != "") printf "gemini weekly: %s\n", qa
    }
  ' "$LOG"
}

while [ $# -gt 0 ]; do
  case "$1" in
    --usage)       need_agy; run_tty "$AGY" usage | grep -E "Limit"; exit 0 ;;
    --models)      need_agy; run_tty "$AGY" models | grep -v Fetching; exit 0 ;;
    --log)         show_log; exit 0 ;;
    --doctor)      doctor 2>&1 | redact; exit 0 ;;
    --prep-media)  [ $# -ge 2 ] || usage; PREP_MEDIA="$2"; shift 2 ;;
    --chunk)       [ $# -ge 2 ] || usage; CHUNK="$2"; shift 2 ;;
    --prompt-file) [ $# -ge 2 ] || usage; PROMPT_FILE="$2"; shift 2 ;;
    --dir)         [ $# -ge 2 ] || usage; DIR="$2"; shift 2 ;;
    --model)       [ $# -ge 2 ] || usage; MODEL="$2"; shift 2 ;;
    --mode)        [ $# -ge 2 ] || usage; MODE="$2"; shift 2 ;;
    --timeout)     [ $# -ge 2 ] || usage; TIMEOUT="$2"; shift 2 ;;
    --worktree)    WORKTREE=1; shift ;;
    --apply)       [ $# -ge 2 ] || usage; DO_APPLY=1; APPLY_PATCH="$2"; shift 2 ;;
    *)             usage ;;
  esac
done

if [ -n "${PREP_MEDIA:-}" ]; then
  prep_media "$PREP_MEDIA"
  exit 0
fi

DIR_ARG="$DIR"
DIR="$(cd "$DIR" 2>/dev/null && pwd -P)" || { echo "error: no such folder: $DIR_ARG" >&2; exit 1; }
case "$PROMPT_FILE" in ""|/*) ;; *) PROMPT_FILE="$PWD/$PROMPT_FILE" ;; esac
case "$LOG" in ""|/*) ;; *) LOG="$PWD/$LOG" ;; esac
case "$PATCH_DIR" in ""|/*) ;; *) PATCH_DIR="$PWD/$PATCH_DIR" ;; esac

if [ "$DO_APPLY" -eq 1 ]; then
  [ "$WORKTREE" -eq 0 ] && [ -z "$PROMPT_FILE" ] || usage
  [ -n "$APPLY_PATCH" ] && [ -f "$APPLY_PATCH" ] || die patch-does-not-apply "patch not found: $APPLY_PATCH"
  case "$APPLY_PATCH" in /*) ;; *) APPLY_PATCH="$PWD/$APPLY_PATCH" ;; esac
  TOP=$(git -C "$DIR" rev-parse --show-toplevel 2>/dev/null) || die patch-does-not-apply "not a git repo: $DIR"
  git -C "$TOP" apply --check "$APPLY_PATCH" || die patch-does-not-apply "patch does not fit the current files; nothing was changed"
  git -C "$TOP" apply "$APPLY_PATCH" || die patch-does-not-apply "patch could not be applied"
  git apply --stat "$APPLY_PATCH"
  exit 0
fi

[ -n "$PROMPT_FILE" ] && [ -f "$PROMPT_FILE" ] || usage
case "$MODE" in plan|accept-edits) ;; *) echo "mode must be plan or accept-edits" >&2; exit 2 ;; esac
if [ "$WORKTREE" -eq 1 ] && [ "$MODE" != "accept-edits" ]; then
  echo "--worktree requires --mode accept-edits" >&2
  exit 2
fi
need_agy

WT=""
WT_ROOT=""
DIFF_TMP=""
TOP=""
KEEP_WT=0
cleanup() {
  set +e
  cd / 2>/dev/null || true
  [ -n "$DIFF_TMP" ] && rm -f -- "$DIFF_TMP"
  if [ -n "$WT" ] && [ "$KEEP_WT" -eq 0 ]; then
    git -C "$TOP" worktree remove --force "$WT" 2>/dev/null || true
    rm -rf -- "$WT" 2>/dev/null || true
    git -C "$TOP" worktree prune 2>/dev/null || true
    rmdir -- "$WT_ROOT" 2>/dev/null || true
  fi
}

RUN_DIR="$DIR"
if [ "$WORKTREE" -eq 1 ]; then
  TOP=$(git -C "$DIR" rev-parse --show-toplevel 2>/dev/null) || die worktree-could-not-be-created "--worktree needs a git repo: $DIR"
  git -C "$TOP" rev-parse --verify HEAD >/dev/null 2>&1 || die worktree-could-not-be-created "repo has no commits yet: $TOP"
  REL=$(git -C "$DIR" rev-parse --show-prefix)

  # agy refuses writes under the system temp dir, so the worktree sits next to the repo.
  WT_ROOT="${AGY_RUN_WORKTREES:-$(dirname "$TOP")/.agy-worktrees}"
  mkdir -p -- "$WT_ROOT" 2>/dev/null || die worktree-could-not-be-created "cannot create worktree folder $WT_ROOT"
  WT=$(mktemp -d "$WT_ROOT/$(basename "$TOP").XXXXXX") || die worktree-could-not-be-created "cannot create a folder in $WT_ROOT"
  trap cleanup EXIT
  DIFF_TMP=$(mktemp "${TMPDIR:-/tmp}/agy-diff.XXXXXX")

  git -C "$TOP" worktree add --quiet --detach "$WT" HEAD || die worktree-could-not-be-created "git worktree add failed in $TOP"
  # Carry uncommitted changes into WT so its index matches the user's state, then diff agy's edits against BASE_TREE.
  git -C "$TOP" diff --no-color --no-ext-diff --no-textconv --src-prefix=a/ --dst-prefix=b/ --binary HEAD > "$DIFF_TMP"
  if [ -s "$DIFF_TMP" ]; then
    git -C "$WT" apply --index --whitespace=nowarn "$DIFF_TMP" || die worktree-could-not-be-created "could not copy your uncommitted changes into the worktree"
  fi
  rm -f -- "$DIFF_TMP"
  DIFF_TMP=""

  while IFS= read -r -d '' f; do
    f="${f%/}"
    if [ ! -L "$TOP/$f" ] && [ -d "$TOP/$f" ] && [ -e "$TOP/$f/.git" ]; then
      printf 'skipped nested repo: %s\n' "$f" >&2
      continue
    fi
    case "$f" in */*) [ -d "$WT/${f%/*}" ] || mkdir -p -- "$WT/${f%/*}" ;; esac
    cp -RpP -- "$TOP/$f" "$WT/$f"
  done < <(git -C "$TOP" ls-files --others --exclude-standard -z)

  git -C "$WT" add -A
  BASE_TREE=$(git -C "$WT" write-tree)
  mkdir -p -- "$WT/$REL"
  RUN_DIR="$WT/$REL"
fi

# Per-run log (TSV): start, seconds, exit, model, mode, dir, prompt, Gemini weekly/5h remaining before -> after.
quota() { quota_of "$(run_tty "$AGY" usage)" Gemini; }
mkdir -p "$(dirname "$LOG")"
[ -s "$LOG" ] || printf 'start\tseconds\texit\tmodel\tmode\tdir\tprompt\tgemini_weekly_5h_before\tgemini_weekly_5h_after\n' > "$LOG"
Q_BEFORE="$(quota || echo ?)"
case "$Q_BEFORE" in
  /|"?") hint agy-not-signed-in "agy reported no quota; it may not be signed in" ;;
  *)
    W="${Q_BEFORE%%/*}"; W="${W%\%}"
    case "$MODEL" in gemini-*)
      [ -n "$W" ] && [ "$W" -lt "$LOW_QUOTA" ] 2>/dev/null && hint low-quota "Gemini weekly quota is at $W%; use Claude subagents until it resets" ;;
    esac ;;
esac
OUT_TMP=$(mktemp "${TMPDIR:-/tmp}/agy-out.XXXXXX")
START="$(date +%s)"
START_HUMAN="$(date '+%Y-%m-%d %H:%M')"

cd "$RUN_DIR"
set +e
run_tty timeout "$TIMEOUT" "$AGY" -p "$(cat "$PROMPT_FILE")" --model "$MODEL" --mode "$MODE" | tee "$OUT_TMP"
RC=${PIPESTATUS[0]}
set -e
if grep -q 'not recognized as a known model' "$OUT_TMP" 2>/dev/null; then
  hint unknown-model "agy does not know the model $MODEL; run agy-run.sh --models"
  [ "$RC" -ne 0 ] || RC=1
elif [ "$RC" -ne 0 ] && grep -Eqi 'not (signed|logged) in|please (sign|log) in|unauthenticated' "$OUT_TMP" 2>/dev/null; then
  hint agy-not-signed-in "agy asked for a sign-in"
fi
rm -f -- "$OUT_TMP"

set +e
if [ "$WORKTREE" -eq 1 ]; then
  cd "$TOP"
  PNAME="$(basename "$PROMPT_FILE")"
  PSTEM="${PNAME%.*}"
  [ -n "$PSTEM" ] || PSTEM="$PNAME"
  PATCH_FILE="$PATCH_DIR/$(date '+%Y%m%d-%H%M%S')-${PSTEM}-$$.patch"
  if mkdir -p -- "$PATCH_DIR" && \
     git -C "$WT" add -A && \
     git -C "$WT" diff --no-color --no-ext-diff --no-textconv --src-prefix=a/ --dst-prefix=b/ --cached --binary "$BASE_TREE" > "$PATCH_FILE"; then
    if [ -s "$PATCH_FILE" ]; then
      printf 'patch: %s\n' "$PATCH_FILE"
      git apply --stat "$PATCH_FILE"
    else
      rm -f -- "$PATCH_FILE"
      echo "patch: none (agy changed nothing)"
    fi
  else
    rm -f -- "$PATCH_FILE" 2>/dev/null || true
    hint patch-does-not-apply "could not save the patch; agy's work is kept in $WT"
    KEEP_WT=1
  fi
fi

Q_AFTER="$(quota || echo ?)"
printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$START_HUMAN" "$(( $(date +%s) - START ))" \
  "$RC" "$MODEL" "$MODE" "$DIR" "$(basename "$PROMPT_FILE")" "$Q_BEFORE" "$Q_AFTER" >> "$LOG"
set -e
exit "$RC"
