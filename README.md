# second-quota

![second-quota: Claude leads, Gemini does the heavy lifting](docs/hero.png)

**Your Google AI Pro quota, working for Claude Code.**

You talk to Claude, the smartest model you have. When a job needs hands rather than judgment, Claude calls in Google's Antigravity CLI (`agy`) like an hourly worker: it writes code Claude has already planned, reads through a pile of files, draws a picture, or listens to a recording Claude can't hear. That work runs on the Antigravity quota that comes with Google AI Pro, which most Claude Code users leave unused, so the same Claude limit gets more done.

- **Claude is the lead.** It plans, decides, writes a precise brief, reviews every change and talks to you.
- **`agy` is the worker.** Gemini models do the bulk reading, the planned code, images Claude cannot make, and they are Claude's ears for audio and video.
- **Quality stays under Claude's control.** Nothing `agy` writes reaches your code before Claude has read the diff and built or tested it.

> Unofficial and experimental. Not affiliated with, endorsed by or supported by Anthropic or Google. It only calls the `agy` CLI you install and sign in to yourself; it does not touch credentials or bypass any limits.

## What goes where

| Job | Who |
|---|---|
| Planning, decisions, reviewing diffs, talking to you | Claude |
| Commit, push, deploy, accounts, payments | Claude, only when you ask |
| Reading 6+ files, scanning a repo or docs, research | `agy`, `gemini-4-hydrogen-medium`, read-only |
| Code changes whose files and edits are already planned | `agy`, `gemini-4-hydrogen-xhigh`, in its own worktree |
| Pictures code can't draw: illustrations, photo-like scenes, store and marketing art | `agy` image generation |
| Listening to audio, watching video with sound: voice recordings, screen recordings of a bug, sound effects | `agy`, `gemini-4-neon-medium`, read-only, on small timed pieces |
| Flat icons, logos, UI, diagrams | Claude, as SVG/code |
| A one-file edit, a short question, anything already in context | Claude: handing it off would cost more than doing it |

Managing a worker isn't free: writing the brief and reviewing the result cost Claude something too. It pays off on large, well-defined jobs and not on tiny ones.

## Results so far

Measured on Claude Pro + Google AI Pro, `agy` 1.5.25, December 2026. Each task ran in its own fresh Claude Code session; Claude usage is the account-wide percentage read at the start and end, with nothing else running. `agy` rounds quota to whole percents, so small numbers are rough.

| Task | agy runs | agy time | Claude had to fix | Claude 5-hour limit | Claude weekly limit | Gemini weekly / 5-hour |
|---|---|---|---|---|---|---|
| iOS app (SwiftUI + Firebase): full-screen photo viewer, up to 5 photos per item (model, upload, offline queue, delete, security rules, tests), gallery and "1/3" badge; 20 files | 5 | 19 min | 1 small thing | +10 points | +1 point | −3 / −10 points |
| Web game (vanilla JS): personal score as a pure function with a test, shown on the result screen and profile | 1 | 2 min | nothing | +2 points | +1 point | 0 / −1 point |
| An illustration (example below) | 1 | 33 s | nothing | small, not measured | — | ≈1 point |
| Listening and watching (test files with known answers, below) | 1 per file | 30–50 s | — | small | — | 0–1 point of the 5-hour |

Every build and test that could run passed on the first try, including 94 security-rule tests. All of the code was written by `agy`; Claude planned and reviewed it.

### Same task, with and without agy

Two tasks were done twice from the same commit, in fresh sessions with the same task text: once with this skill, once by Claude alone (no `agy`, no subagents). Token totals come from the session transcripts; "cost" weighs them like API prices (output 5×, cache reads 0.1×, cache writes 1.25× input).

| Task | Claude 5-hour limit | Output tokens | Cache reads | Weighted cost | Wall time | Result |
|---|---|---|---|---|---|---|
| iOS game (SwiftUI): personal score + Game Center leaderboards, 12 files, ~310 lines. **With agy** | +2 points | 19.0 K | 2.63 M | 0.49 M | 13 min | builds, 38 tests pass, 0 fixes |
| Same task, **Claude alone** | +3 points | 26.8 K | 3.38 M | 0.61 M | 4 min | builds after 2 fixes, 39 tests pass |
| Web game: personal score, 3 files, ~45 lines. With agy / Claude alone | +2 / +2 points | — | — | — | 3 / 2 min | same |

What this shows so far:
- **On a mid-sized task the saving is about 20%, not more.** Most of Claude's cost is reading the project and the conversation, and Claude still does that to plan and review. `agy` only takes over the writing.
- **It is slower.** `agy` start-up and the patch round trip made the job three times longer.
- **Quality was the same.** Both versions made nearly the same design; each had one small advantage the other lacked.
- **Small tasks gain nothing**, as expected, which is why they stay with Claude.
- The larger win is likely on big jobs (the 20-file task above) and on bulk reading, where Claude doesn't have to load the files at all. That comparison is not measured yet.

### Claude's ears

Claude can't hear. The usual workaround, a speech-to-text tool, turns audio into plain text and loses the tone, every sound that isn't speech, and the moment a sentence is cut off and started again. Gemini takes sound and picture together. The idea comes from [a video by Avenox](https://www.youtube.com/watch?v=rPlNCav-MmY); these are our own tests, on files made so the right answer was known:

| Test | `gemini-4-neon-medium` | `gemini-4-carbon-medium` |
|---|---|---|
| 40 s clip: 6 sentences (one cut off and restarted), 8 sounds that aren't speech (chimes, a beep, noise), one spoken note to the editor | 6/6, 8/8, restart and note found; 49 s; 1 point of 5-hour | same; 176 s; 5 points |
| 24 s phone screen recording with narration showing a save error | every screen, its text, all narration and the bug with its evidence; 40 s; 0 points | same; 96 s; 2 points |
| A broken first version of that file: one sentence 14 times, nothing else | heard only that sentence, 12 of 14 starts at the right second; invented no sounds | all 14; invented no sounds |
| 11-minute recording, 111 MB | refused: over agy's 100 MB limit | — |
| Same, compressed to one file | right word, wrong time (02:00 instead of 09:30) | — |
| Same, cut into 2-minute pieces named by start second | right word, right time (09:30) | — |

So `agy-run.sh --prep-media FILE` always cuts recordings into compressed pieces named by their start second, and Neon, faster and cheaper here, is the default. The voice was synthetic, so reading emotion in a real voice wasn't tested. Recordings are sent to Google: keep private or health data out.

Antigravity also offers Claude models, but their quota there is much smaller; route work to Gemini and keep those as a fallback.

<details>
<summary>Another image from the same test</summary>

![A café terrace on a narrow Istanbul street, generated by agy](docs/example-image.jpg)

One prompt, 33 seconds, 1024×1024.
</details>

## Install

Requirements: macOS or Linux, [Claude Code](https://claude.com/claude-code), and a Google account with Antigravity access (Google AI Pro or Ultra gives the larger quota).

1. Install the Antigravity CLI and sign in: <https://antigravity.google/docs/getting-started>
2. Install the skill:
   ```bash
   git clone https://github.com/kerem-sahin/second-quota.git
   cd second-quota
   ./install.sh --add-claude-md
   ```

`install.sh` checks that `agy` is installed and signed in, links the skill into `~/.claude/skills/` (so a `git pull` updates it) and, with `--add-claude-md`, adds the routing rules in [`claude-md-snippet.md`](claude-md-snippet.md) to `~/.claude/CLAUDE.md`; without the flag it only prints them. Running it again changes nothing. It never replaces an existing skill folder unless you pass `--force`, which keeps the old one as a `.bak`. If `agy` isn't at `~/.local/bin/agy`, set `AGY_BIN=/path/to/agy`.

**Already have delegation rules?** If your CLAUDE.md already sends work to subagents or picks models per job, the appended rules can overlap with them. `install.sh` warns when it sees such rules; then ask Claude Code: "Review my CLAUDE.md for second-quota". It proposes one merged routing table (job, first choice, fallback) in a separate draft, keeping your own thresholds and language, and changes nothing without your OK.

<details>
<summary>Manual install</summary>

```bash
git clone https://github.com/kerem-sahin/second-quota.git
mkdir -p ~/.claude/skills
cp -R second-quota/skills/antigravity-delegate ~/.claude/skills/
cat second-quota/claude-md-snippet.md >> ~/.claude/CLAUDE.md   # optional, recommended
```
</details>

## Use

Work as usual; Claude decides when to call `agy`. You can also ask for it directly:

- "Scan this repo with Antigravity and tell me where the payment code lives."
- "Plan the change, then have agy implement it."
- "Make an illustration for the onboarding screen with agy."

**Tip: one short, fresh Claude session per task.** In a long session Claude re-reads the whole conversation every turn, so the same work costs much more. Start a new session for each request you would normally make in one go, with a short handoff file if there's context to carry over.

The script on its own:

```bash
S=~/.claude/skills/antigravity-delegate/agy-run.sh
$S --usage                                   # remaining Antigravity quota
$S --models                                  # current model ids
$S --log                                     # totals of past runs
$S --doctor                                  # setup check for bug reports
$S --prep-media talk.mov                     # audio/video -> timed pieces for agy (needs ffmpeg)
$S --prompt-file brief.txt --dir ~/my-repo --mode plan                      # read-only
$S --prompt-file brief.txt --dir ~/my-repo --mode accept-edits --worktree   # edits, returned as a patch
$S --apply ~/.local/state/agy-run/patches/<file>.patch --dir ~/my-repo
```

## How it works

```
You ──► Claude Code: plans, writes a precise brief
            │
            ▼
        agy-run.sh ──► agy -p "<brief>" --model gemini-… --mode plan | accept-edits
            │            (with --worktree: in a temporary copy of your repo)
            ▼
        Claude reads the answer or the patch, applies it, builds/tests, reports to you
```

- **Read-only by default.** `--mode plan` can't change files; `--mode accept-edits` is used only for planned changes.
- **`--worktree` keeps `agy` out of your checkout.** It works in a temporary git worktree next to the repo (`../.agy-worktrees/`, or `AGY_RUN_WORKTREES`) that starts from your current state, uncommitted and untracked files included. Its changes come back as a patch in `~/.local/state/agy-run/patches/` and the worktree is deleted. `--apply` checks the patch first and changes nothing if it doesn't fit. Git-ignored files (build output, `.env`, `node_modules`) are not copied.
- **Every run is logged** to `~/.local/state/agy-run/runs.tsv`: time, duration, exit code, model, mode, folder, brief, Gemini quota before and after. `--log` sums it up.
- **`agy` never commits, pushes, deploys or builds** in this setup.
- `agy` prints nothing without a terminal, so the script runs it in a pseudo-terminal (`script`) and strips the escape codes.

## Limits

- It spends your Antigravity quota, which has its own weekly and 5-hour limits. Claude stops using it below 10% weekly.
- Each call has a start-up cost of about half a minute, so small jobs stay with Claude.
- Results are only as good as the brief, and the report says what `agy` meant to do, not what it did: Claude always reads the diff.
- Images come from `agy`'s own image tool; for images your app generates for its users, call the Gemini API from the app instead.
- Model ids change between `agy` releases; check `--models` and update the skill if needed.

## Troubleshooting

Start with `~/.claude/skills/antigravity-delegate/agy-run.sh --doctor`. It checks `agy`, sign-in, quota, models, the skill link and the CLAUDE.md rules in one block, with your home folder, user name and e-mail hidden, so you can paste it into a [bug report](https://github.com/kerem-sahin/second-quota/issues/new?template=bug.yml).

Every error from `install.sh` and `agy-run.sh` ends with a `help:` link to one of these entries.

### agy not found
The script looks for `agy` at `~/.local/bin/agy`. Install it from <https://antigravity.google/docs/getting-started>, or if it lives elsewhere: `export AGY_BIN="$(command -v agy)"`.

### agy not signed in
`agy` reported no quota, or asked for a sign-in. Run `agy` once in a terminal and sign in with your Google account; then `agy-run.sh --usage` should list your limits.

### Low quota
Your Gemini weekly quota is under 10%. Nothing breaks, but Claude should use its own subagents until the reset date shown by `agy-run.sh --usage`.

### Unknown model
`agy` releases rename models now and then. Run `agy-run.sh --models` and pass a listed id with `--model`; if the default (`gemini-4-hydrogen-xhigh`) is gone, `git pull` this repo or open an issue.

### Patch does not apply
Your files changed since `agy` started, so its patch no longer fits; `--apply` changed nothing. Have Claude rerun the task on the current state, or apply by hand with `git apply --3way <patch>`.

### Worktree could not be created
`--worktree` needs a git repo with at least one commit and a writable folder next to it. Run `git init && git commit --allow-empty -m init` in a new repo, or set `export AGY_RUN_WORKTREES=~/agy-worktrees`.

### ffmpeg not found
Only needed for audio and video. `brew install ffmpeg` on macOS, `sudo apt install ffmpeg` on Debian/Ubuntu.

### Audio or video fails
ffmpeg could not read the file, or `agy` said a file is over 100 MB. Check the file plays, then run `--prep-media` again with smaller pieces: `--chunk 60`.

### Skill folder already exists
`~/.claude/skills/antigravity-delegate` is from an older install. Run `./install.sh --force`; the old folder is kept as `.bak`.

## Türkçe

Claude Code kullanıyorsan ve Google AI Pro üyeliğin varsa (öğrenciler çoğu zaman ücretsiz ya da indirimli alıyor), Claude limitin biterken Antigravity kotan boşta kalıyor. Bu skill ile sen yine Claude'la konuşursun: Claude planlar, karar verir, kontrol eder. Planı belli kodu yazmak, çok sayıda dosyayı okumak ve görsel üretmek gibi işleri gerektiğinde, saatlik eleman çağırır gibi Antigravity CLI'a (`agy`) yaptırır. Böylece aynı Claude limitiyle daha çok iş çıkar.

Kurulum: `agy`'yi kurup giriş yap, sonra repoyu klonla ve `./install.sh --add-claude-md` çalıştır. CLAUDE.md'nde zaten alt ajan ya da model kuralların varsa Claude Code'a "Review my CLAUDE.md for second-quota" de; çakışmaları tek tabloda birleştiren bir taslak önerir. Gerçek işlerdeki ölçümler yukarıda ("Results so far"). Aynı işi agy'li ve agy'siz yaptırdığımız karşılaştırmada orta boy bir işte Claude maliyeti yaklaşık %20 düştü, iş ise üç kat uzun sürdü; küçük işte fark yok. Claude ses duyamıyor; ses kaydı ya da konuşmalı ekran kaydı verince Claude onu `--prep-media` ile parçalayıp Gemini Neon'a dinletiyor. Testte cümleleri, sesleri ve saniyelerini doğru buldu. Bir şey ters giderse `agy-run.sh --doctor` çalıştır; hata mesajları "Troubleshooting" bölümündeki çözüme bağlantı verir. İpucu: her iş için kısa, yeni bir Claude oturumu aç; uzun oturumda maliyet şişer. Resmî bir Anthropic ya da Google ürünü değildir, deneyseldir.

## License

MIT
