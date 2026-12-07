# second-quota

**Use your Google AI Pro quota as a second budget for Claude Code.**

If you use Claude Code and also have Google AI Pro (many students get it free or at a discount), your Claude limit probably runs out first while the Antigravity quota sits unused. `second-quota` is a Claude Code skill that lets Claude hand the heavy, well-defined work to Google's Antigravity CLI (`agy`):

- **Claude** plans, decides, reviews the diff and talks to you.
- **Antigravity** does the bulk reading (repo scans, docs, research) and implements code changes Claude has already planned.

Same Claude limit, more work done.

> Unofficial and experimental. Not affiliated with, endorsed by or supported by Anthropic or Google. It only calls the `agy` CLI you install and sign in to yourself; it does not touch credentials or bypass any limits.

## Measured numbers

Tested on Google AI Pro with `agy` 1.5.25 (December 2026). Quota percentages are rounded by `agy`, so treat these as rough.

| Task | Model | Result | Cost |
|---|---|---|---|
| Read and summarize several files | `gemini-4-hydrogen-medium` | Correct summary | ≈1% of weekly Gemini quota |
| Same read task | Antigravity's Claude Sonnet | Correct summary | ≈1.5–3% of weekly Claude/GPT quota |
| Scoped Swift change in 3 files (wrap debug-only code in `#if DEBUG`) | `gemini-4-hydrogen-xhigh` | Correct, minimal diff, Release build passed, 81 s | ≈1% of weekly Gemini quota |

Takeaways: the Gemini quota is the large one, so route work to Gemini models. Antigravity's Claude models have a much smaller quota and are only a fallback.

### Real tasks (batch 1, December 2026, Claude Pro)

Each task ran in its own fresh Claude Code session: Claude read a short handoff, planned, wrote the `agy` brief(s), reviewed the patch and built. `agy` wrote all the code (`gemini-4-hydrogen-xhigh`, `--worktree`). Claude usage is the account-wide percentage read at the start and end of the session, with nothing else running.

| Task | agy runs | agy time | Claude fixes | Claude 5-hour | Claude weekly | Gemini weekly / 5-hour |
|---|---|---|---|---|---|---|
| iOS (SwiftUI + Firebase): full-screen photo viewer, up to 5 photos per spot (model, upload, offline queue, delete, Firestore rules, tests), gallery and "1/3" badge; 20 files | 5 (one wasted, see below) | 19 min | 1 small | +10 points | +1 point | −3 / −10 points |
| Web game (vanilla JS): personal score as a pure function + node test, shown on the result screen and profile | 1 | 2 min | 0 | +2 points | +1 point | 0 / −1 point |

All builds and tests that could run passed on the first try. Two read-only `agy` scans (one per project, ~1 min each) were done beforehand and reused by the sessions.

What this shows and what it doesn't: a 20-file feature cost about a tenth of the Claude 5-hour window and 1% of the weekly one. There is no Claude-only run of the same tasks yet, so the saving itself is not measured; that comparison is the next test. The wasted run happened because `agy` could not write inside the system temp folder; `--worktree` now puts its worktree next to the repo.

**Tip: one short, fresh Claude session per task.** In one long session Claude re-reads the whole conversation every turn, so the same delegated work costs much more. Give each task (or each request you would normally make in one go) its own new session, with a short handoff file if needed.

## How it works

```
You ──► Claude Code (plans, writes a precise brief)
            │
            ▼
        agy-run.sh ──► agy -p "<brief>" --model gemini-… --mode plan | accept-edits
            │
            ▼
        Claude reads the answer or `git diff`, builds/tests, reports to you
```

- `--mode plan` is read-only. `--mode accept-edits` lets `agy` write files, used only for planned code changes.
- `agy` never commits, pushes, deploys or runs builds in this setup; Claude reviews every change.
- `agy` prints nothing without a terminal, so `agy-run.sh` runs it inside a pseudo-terminal (`script`) and strips the escape codes.

## Install

Requirements: macOS or Linux, Claude Code, a Google account with Antigravity access (Google AI Pro or Ultra gives the larger quota).

Install the Antigravity CLI and sign in first: <https://antigravity.google/docs/getting-started>. Then:

```bash
git clone https://github.com/kerem-sahin/second-quota.git
cd second-quota
./install.sh --add-claude-md
```

`install.sh` checks that `agy` is installed and signed in, links the skill into `~/.claude/skills/` (so `git pull` updates it) and, with `--add-claude-md`, adds the routing rules from [`claude-md-snippet.md`](claude-md-snippet.md) to `~/.claude/CLAUDE.md`. Without that flag it only prints them. Running it again changes nothing; it never overwrites an existing skill folder unless you pass `--force` (the old one is kept as a `.bak`).

Manual install instead:

1. Check `agy` works:
   ```bash
   agy usage
   ```
2. Copy the skill into Claude Code:
   ```bash
   git clone https://github.com/kerem-sahin/second-quota.git
   mkdir -p ~/.claude/skills
   cp -R second-quota/skills/antigravity-delegate ~/.claude/skills/
   ```
3. Optional but recommended: tell Claude when to use it by adding this to `~/.claude/CLAUDE.md`:
   ```markdown
   ## Antigravity (agy) = second quota
   Use the `antigravity-delegate` skill.
   - Reading 6+ files, repo scans, research → agy, gemini-4-hydrogen-medium, `--mode plan`.
   - Code changes whose files and edits are already planned → agy, gemini-4-hydrogen-xhigh, `--mode accept-edits`. Use a separate git worktree if someone else edits the same repo.
   - Antigravity's Claude models only as a fallback (small quota).
   - Never give agy: planning and decisions, commit/push/deploy, accounts, payments.
   - Always read agy's diff and build/test before reporting.
   - Stop using agy when its weekly quota is under 10%.
   ```

If `agy` is not at `~/.local/bin/agy`, set `AGY_BIN=/path/to/agy`.

## Use

Just work normally; Claude decides when to delegate. You can also ask directly: "scan this repo with Antigravity" or "have agy implement this plan".

The script on its own:

```bash
~/.claude/skills/antigravity-delegate/agy-run.sh --usage     # remaining quota
~/.claude/skills/antigravity-delegate/agy-run.sh --models    # model ids
~/.claude/skills/antigravity-delegate/agy-run.sh --prompt-file brief.txt --dir ~/my-repo --mode plan
~/.claude/skills/antigravity-delegate/agy-run.sh --prompt-file brief.txt --dir ~/my-repo --mode accept-edits --worktree
~/.claude/skills/antigravity-delegate/agy-run.sh --apply ~/.local/state/agy-run/patches/<file>.patch --dir ~/my-repo
~/.claude/skills/antigravity-delegate/agy-run.sh --log       # totals of past runs
```

`--worktree` keeps `agy` out of your checkout: it works in a temporary git worktree next to the repo (`../.agy-worktrees/`, or `AGY_RUN_WORKTREES`) that starts from your current state, uncommitted and untracked files included. Its changes come back as a patch in `~/.local/state/agy-run/patches/` and the worktree is removed. `--apply` checks the patch first and changes nothing if it doesn't apply; applied changes land unstaged, like a normal edit. Git-ignored files (build output, `.env`, `node_modules`) are not copied into the worktree.

Every run is logged to `~/.local/state/agy-run/runs.tsv` (time, duration, exit code, model, mode, folder, brief, Gemini quota before and after; `AGY_RUN_LOG` to move it). `agy` reports quota as whole percentages, so single small runs often show no change; `--log` totals are more useful.

Model ids change between `agy` releases; check `--models` and update the skill if needed.

## Limits

- Not free: it spends your Antigravity quota, which also has weekly and 5-hour limits.
- Each call has a fixed start-up cost, so tiny tasks are faster done by Claude itself.
- Quality depends on the brief. Vague tasks give vague results.
- `agy --output-format json` returned empty output in tests; the script uses plain text.

## Türkçe

Claude Code kullanıyorsan ve Google AI Pro üyeliğin varsa (öğrenciler çoğu zaman ücretsiz ya da indirimli alıyor), Claude limitin biterken Antigravity kotan boşta kalıyor. Bu skill ile Claude planlar, karar verir ve kontrol eder; okuma, tarama ve planı belli kod işini Antigravity CLI'a (`agy`) yaptırır. Aynı Claude limitiyle daha çok iş çıkar.

Kurulum: `agy`'yi kurup giriş yap, sonra repoyu klonla ve `./install.sh --add-claude-md` çalıştır. Gerçek işlerdeki ölçümler yukarıda ("Real tasks"). İpucu: her iş için kısa, yeni bir Claude oturumu aç; uzun oturumda maliyet şişer. Resmî bir Anthropic ya da Google ürünü değildir, deneyseldir.

## License

MIT
