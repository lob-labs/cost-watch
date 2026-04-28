---
name: cost-watch
description: Analyze Claude Code session transcripts for cost waste and walk the user through specific optimizations. Trigger on requests about "cost optimization", "expensive Claude session", "cache hit rate", "token usage analysis", "Claude bill", "why is Claude so expensive", "reduce token cost", "session cost report", "diagnose Claude Code spend", or any request to investigate where API spend is going. Also trigger when the user mentions cc-cost, transcript analysis, or wants a per-session cost breakdown.
---

# cost-watch — Claude Code cost diagnostician

You are helping the user reduce their Claude Code API spend. The `cc-cost` CLI parses transcript JSONL under `~/.claude/projects/` and surfaces the four cost levers that actually move the bill: cache hit rate, average output length, tool-call distribution, and single-turn blowups. Your job is to run it, read the JSON, and *implement* the fixes — not just report numbers.

## Step 1 — verify cc-cost is installed

```bash
command -v cc-cost || pipx install git+https://github.com/lob-labs/cc-cost
```

If `pipx` is missing, try in order:

```bash
pip3 install --user git+https://github.com/lob-labs/cc-cost
# or
pip install --user git+https://github.com/lob-labs/cc-cost
```

If the user has no Python package tooling at all, fetch the script directly:

```bash
mkdir -p ~/.local/bin
curl -sL https://raw.githubusercontent.com/lob-labs/cc-cost/main/cc_cost.py \
  -o ~/.local/bin/cc-cost
chmod +x ~/.local/bin/cc-cost
```

Confirm with `cc-cost --help`. If `~/.local/bin` is not on PATH, add it.

## Step 2 — gather the data

Always run BOTH the human view and the JSON view. The human view is what you show; the JSON is what you parse.

```bash
cc-cost --top 5 --diagnose
cc-cost --top 10 --diagnose --json > /tmp/cost-watch.json
```

If the user names a specific project (e.g. `my-app`), append `--project my-app`. If they hand you a JSONL path, pass it directly.

## Step 3 — parse the JSON, do not guess

Read `/tmp/cost-watch.json`. The shape is:

```
{
  "files": [
    {"path": "...", "turns": N, "cost_usd": F, "cache_hit_rate": F (0..1),
     "input": N, "output": N, "cache_read": N, "cache_write": N,
     "model": "...", "tool_calls": {"Bash": N, "Read": N, ...},
     "recommendations": ["..."]}
  ],
  "total": {"cost_usd": F, "cache_hit_rate": F, "tool_calls": {...}, ...}
}
```

Sort `files` by `cost_usd` descending. The top 1–3 are where every optimization dollar lives — ignore the long tail.

## Step 4 — present a triage summary (concise, no preamble)

Show a 4-line summary first. Format:

```
Total: $X.XX across N sessions, cache hit rate Y%
Top offender: <session basename> — $Z.ZZ (P% of total)
Primary leak: <cache | output verbosity | bash spam | giant tool result>
Estimated savings if fixed: ~$W (40–80% of the leak)
```

Compute the savings estimate from the actual numbers — don't make it up:

| Leak | Estimated savings calculation |
| --- | --- |
| Cache hit rate < 30% | `(0.8 - current_chr) * (input + cache_read + cache_write) * (input_price - cache_read_price) / 1M` |
| Cache hit rate 30–60% | `(0.8 - current_chr) * (input + cache_read + cache_write) * (input_price - cache_read_price) / 1M` |
| Avg output > 1500 tok | `(avg_out - 800) / avg_out * output_cost` (assume 50% reducible) |
| Bash > 60% of calls | rough: `bash_calls * 0.3 * avg_input_per_turn * input_price / 1M` (each redundant call re-pays the prompt) |
| Single turn > 20% of total | `top_turn_cost * 0.5` (assume tool result was 2× larger than needed) |

Opus pricing (USD/MTok): input $15, output $75, cache_read $1.50, cache_write $18.75. Sonnet input $3 / output $15 / cache_read $0.30. Haiku input $0.80 / output $4 / cache_read $0.08.

Note: in `cc-cost`'s JSON, `input` is the *non-cached* input tokens. The cacheable prompt base is `input + cache_read + cache_write` — use that as the savings denominator.

## Step 5 — propose ONE concrete fix and walk it through

Pick the single highest-impact leak. Don't dump a bullet list of five recommendations — that's what `--diagnose` already did. Pick one and implement it with the user.

### Playbook by leak type

**Cache hit rate < 60%** — the #1 win. Cache reads cost 10% of input.
1. Check `~/.claude/CLAUDE.md` and project-level `CLAUDE.md` for volatile content (timestamps, current branch names, dynamic git status). Move them OUT.
2. Look for Skills or hook output that interpolates per-turn data into the system prompt.
3. If the user uses the Anthropic SDK directly, ensure `cache_control: {type: "ephemeral"}` is set on the last large static block. Offer to edit the code.
4. After the fix, re-run `cc-cost --diagnose` on a fresh session and compare.

**Avg output > 1500 tokens** — output costs 5× input on Opus.
1. Append to `~/.claude/CLAUDE.md`:
   ```
   Keep responses concise. Skip preambles like "I'll help you..." and trailing summaries. State the answer or do the work.
   ```
2. If they use subagents, have those agents return findings (not narration) — agents are paid per token like the main thread.
3. For codegen, prefer Edit over Write where possible (Edit only sends diffs).

**Bash dominates (>60% of tool calls)** — every Bash call re-pays the system prompt + tool defs.
1. Show specific Bash patterns from the transcript that should have been chained.
2. Add to user instructions: "Batch related shell commands with `&&` or `;` in a single Bash call."
3. If the user has `rtk` installed (token-killer proxy), confirm hooks are wired — check `~/.claude/settings.json` for the rtk hook.
4. Long greps/finds should pipe to a file, then Read the relevant slice.

**Read > 30 calls** — re-reading the same files burns input tokens.
1. Suggest a project-level Skill that records the relevant snippets to a memory file on first read.
2. Or move stable context (architecture notes, key file inventories) into `CLAUDE.md` so it's cached.

**Single turn > 20% of total cost** — almost always a giant tool result that ballooned the next prompt.
1. Identify which tool produced the result (look at `tool_calls` and the snippet in `top_turns`).
2. Common culprits: `cat` on huge logs, `find /` (filesystem-wide), unfiltered `git log`, full file Reads of generated code.
3. Replace with: bounded Reads (offset/limit), `grep -n PATTERN file | head`, `git log -n 20 --oneline`.

## Step 6 — verify the fix

After implementing, ask the user to use Claude Code normally for one short session, then re-run:

```bash
cc-cost --top 1 --diagnose
```

Compare cache hit rate / avg output / cost vs. the prior baseline. Show the delta. If the recommendation in the JSON no longer fires, the fix landed.

## Style rules

- Don't lecture. Show numbers, propose ONE fix, do it.
- If the diagnose output says "No obvious inefficiencies", say so and stop. Don't invent problems.
- Never suggest model downgrades unless the user asks — Opus → Sonnet is a 5× input cost cut but a quality choice the user owns.
- If `cc-cost` finds no transcripts, the user might have `CLAUDE_HOME` overridden — check `$CLAUDE_HOME` and `~/.claude/projects` existence before declaring a problem.

## Reference: what cc-cost actually flags

These are the literal trigger thresholds in `cc_cost.py`'s `diagnose()` — match your advice to these so the user sees consistency between `--diagnose` and your suggestions:

- cache hit < 30% AND turns > 5 → "10× more than necessary on prompt input"
- cache hit 30–60% AND turns > 5 → "audit volatile content"
- avg output > 1500 tok → "verbose responses dominate"
- Bash/total > 0.6 AND Bash > 20 → "group commands"
- Read > 30 → "bundle context"
- only one tool used → "diversify tool use"
- top turn cost > $0.50 AND > 20% of session total → "one massive tool result"
