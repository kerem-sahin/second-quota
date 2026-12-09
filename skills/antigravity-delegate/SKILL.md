---
name: antigravity-delegate
description: Hand well-defined work from Claude Code to Google Antigravity's CLI (agy) so it runs on the user's Google AI Pro/Ultra quota instead of their Claude limit. Use for multi-file reading, repo scans, research summaries, clearly scoped code edits that the main model has already planned, and for listening to audio or watching video (Claude cannot hear; agy can). Claude keeps planning, decisions, review, commits and anything touching shared resources. Also use when the user asks to review their CLAUDE.md for second-quota. Requires agy installed and signed in.
---

# antigravity-delegate

The main model plans; Antigravity executes; the main model reviews. Antigravity is a second quota, not an unlimited one: in tests one small task cost about 1% of the weekly Gemini quota and about 1.5–3% of the weekly Claude/GPT quota on Google AI Pro. Each call has a fixed start-up cost, so tiny jobs are not worth sending.

## When to send work

| Work | Where |
|---|---|
| Read/summarize 6+ files, scan a repo or docs, research | agy, `gemini-4-hydrogen-medium`, `--mode plan` |
| Clearly scoped code change you already planned (files, lines, rules known) | agy, `gemini-4-hydrogen-xhigh`, `--mode accept-edits` |
| Second opinion on a hard decision | agy, `gemini-4-hydrogen-xhigh`, `--mode plan` |
| Images code cannot draw (illustrations, photo-like scenes, store or marketing art) | agy, `gemini-4-hydrogen-medium`, `--mode accept-edits`, see "Images" |
| Listening to audio or watching video with sound: voice recordings, screen recordings of bugs, sound effects, tone, edits | agy, `gemini-4-neon-medium`, `--mode plan`, see "Audio and video" |
| Antigravity's Claude models (`claude-sonnet-5-5-*`) | Only as a fallback: their quota is small |
| Planning, decisions, reviewing diffs, commits, push, deploy, accounts, payments | Never: main model |
| iOS Simulator, parallel edits to `project.pbxproj`, builds while another agent builds | Never |
| One-file edit, short question, anything already in context | Do it yourself |

Before a large batch, check quota with `agy-run.sh --usage`. If the relevant weekly limit is under ~10%, fall back to Claude subagents.

## How to call

Write the brief to a file in the scratchpad, then run:

```bash
~/.claude/skills/antigravity-delegate/agy-run.sh --prompt-file BRIEF.txt --dir /path/to/repo [--model ID] [--mode plan|accept-edits]
```

Defaults: `gemini-4-hydrogen-xhigh`, `--mode plan` (read-only), 900 s timeout. `--mode accept-edits` lets it write files; use it only for code tasks. Never pass `--dangerously-skip-permissions`. Run it with a Bash timeout of at least the task's timeout.

If the main model or another agent may edit the same repo at the same time, add `--worktree` (accept-edits only): agy works in a temporary git worktree that starts from the repo's current state (uncommitted and untracked files included, ignored files not), the script saves agy's changes as a patch, prints `patch: <path>` and its stat, and removes the worktree. Review the patch, then apply it unstaged with `agy-run.sh --apply <path> --dir /path/to/repo` (it checks first and changes nothing if the patch doesn't apply).

`agy-run.sh --log` sums up past runs (per model: runs, minutes, failures; Gemini weekly quota first → last).

## Brief template

```
Task (<language/framework>, project "<name>"). Read CLAUDE.md / AGENTS.md in this folder first and follow it.

Goal: <what and why, 1-3 sentences>.

Change ONLY these places:
1. <path>:<lines> — <exact change>
2. ...

Rules: <project rules that matter here>. Minimal diff, keep existing style, no new comments unless one short line is needed, don't touch other files, don't rename anything, don't run shell commands, builds or git.
When done, reply with a short list of what you changed per file.
```

For read-only work, state the question, the paths or folders, what to ignore, and the answer length; add "Do not modify any files."

## Images

agy can generate raster images through its `image-generator` subagent (`generate_image`); Claude cannot. Flat icons, logos and UI are still better as code (SVG) by Claude. In a test a 1024×1024 PNG took 33 s and about 1% of the 5-hour Gemini quota.

Brief: describe the picture (subject, style, colors, mood, aspect, "no text" if wanted), name the output file and folder, and add: "Use a real image generation tool only; do not draw it with code (no SVG, Python or HTML). If you have no such tool, create no file and say so. Reply with the tool used, file path and pixel size." Run it with `--dir` set to the target folder (not the system temp folder), then look at the image yourself before using it.

## Audio and video

Claude cannot hear, and sees video only as separate frames. agy's Gemini models take sound and picture together: speech with its tone, sounds that are not speech (a horn, a click, an error tone), a sentence cut off and started again, and what is on screen while someone talks. Use it when the user gives a recording, a screen capture with narration, a sound effect to judge, or a video to cut; not for a still screenshot (Claude reads those itself).

Tested (December 2026, synthetic test files with known answers): `gemini-4-neon-medium` found 6/6 sentences, 8/8 non-speech sounds and the restarted sentence in a 40 s clip, and read every screen, line of narration and the bug in a 24 s screen recording, in 30–50 s per run and 0–1% of the 5-hour Gemini quota. `gemini-4-carbon-medium` was as accurate, 2–4 times slower and used 2–10%. When nothing is there it said so instead of inventing sounds.

1. Prepare the file: `agy-run.sh --prep-media FILE [--chunk SECONDS]` (needs ffmpeg). It cuts the file into pieces of 120 s by default, compressed and named by their start second (`parca-0480s.m4a` starts at 08:00), in a new folder under `~/.local/state/agy-run/media/` that it prints as `media: <dir>`; folders older than 7 days are removed. Always do this: agy refuses files over 100 MB, and on one 11-minute file it heard the right word but gave 02:00 for 09:30; cut into pieces it gave 09:30.
2. Run with `--dir <that folder> --model gemini-4-neon-medium --mode plan`.
3. Brief: say the pieces are consecutive parts of one recording and how the names map to time; ask exactly what you need (sentences with mm:ss of the full recording, sounds that are not speech, tone, what is on screen, the bug being shown); ask for "emin değilim" (or "not sure") instead of guesses, and for a plain statement if it cannot hear or watch the files. Add "Do not modify any files."
4. Treat the answer as notes from a good listener, not as proof: check timestamps that matter (e.g. extract a frame with ffmpeg and look at it) before cutting or fixing anything.

Recordings go to Google. Do not send recordings with health or patient data, other people's private conversations, or anything the user has not shared for this purpose.

## Reviewing the user's CLAUDE.md

Do this right after installation, or when the user asks to review their CLAUDE.md for second-quota. Many users already have delegation rules (subagents, model choices, "read 6+ files with a cheap model"), and the snippet appended by `install.sh` then repeats or contradicts them.

1. Read `~/.claude/CLAUDE.md` (and the project's CLAUDE.md if the user names one).
2. Look for: subagent or model routing for the same jobs agy takes (bulk reading, planned code, images); duplicate or outdated agy sections (no image line, a manual worktree instead of `--worktree`); rules agy must not break (commits, shared resources such as simulators or build locks); thresholds that differ between sections.
3. Propose one routing table: job | first choice | fallback. Keep the user's own thresholds, wording and language; change as little as possible. Jobs that need Claude's tools (simulator, MCP, browser) or Claude-quality review stay with Claude subagents.
4. Write the proposal to a separate draft file, show the user what changes and why, and replace their CLAUDE.md only after an explicit yes, keeping a backup.

## After every run

- The report says what agy meant to do, not what it did. Read `git diff` yourself.
- Build or test as the project requires (one build at a time per project).
- Commit only when the user asks.

## Known quirks (agy 1.5.x)

- Without a TTY, `agy -p` hangs or prints nothing; `agy-run.sh` wraps it in `script` with stdin closed.
- `--output-format json` returned empty output in tests; use the default text.
- Quota percentages are rounded, so single small tasks may show 0–2% changes.
- Model ids change with releases: `agy-run.sh --models`.
