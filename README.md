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

Takeaways: the Gemini quota is the large one, so route work to Gemini models. Antigravity's Claude models have a much smaller quota and are only a fallback. Larger or vaguely defined coding tasks have not been tested much yet; keep briefs precise.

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

1. Install the Antigravity CLI and sign in: <https://antigravity.google/docs/getting-started>. Check it works:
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
```

Model ids change between `agy` releases; check `--models` and update the skill if needed.

## Limits

- Not free: it spends your Antigravity quota, which also has weekly and 5-hour limits.
- Each call has a fixed start-up cost, so tiny tasks are faster done by Claude itself.
- Quality depends on the brief. Vague tasks give vague results.
- `agy --output-format json` returned empty output in tests; the script uses plain text.

## Türkçe

Claude Code kullanıyorsan ve Google AI Pro üyeliğin varsa (öğrenciler çoğu zaman ücretsiz ya da indirimli alıyor), Claude limitin biterken Antigravity kotan boşta kalıyor. Bu skill ile Claude planlar, karar verir ve kontrol eder; okuma, tarama ve planı belli kod işini Antigravity CLI'a (`agy`) yaptırır. Aynı Claude limitiyle daha çok iş çıkar.

Kurulum için yukarıdaki "Install" adımlarını izle. Resmî bir Anthropic ya da Google ürünü değildir, deneyseldir.

## License

MIT
