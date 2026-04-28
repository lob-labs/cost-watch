# cost-watch

A Claude Code Skill that diagnoses where your Claude API spend is going and walks you through specific fixes — not just a list of recommendations.

It wraps [`cc-cost`](https://github.com/lob-labs/cc-cost), parses the JSON output, and turns the four cost-optimization levers (cache hit rate, output verbosity, tool distribution, single-turn blowups) into concrete edits to your `CLAUDE.md`, settings, or workflow.

## What you get

When activated, Claude will:

1. Run `cc-cost --top 5 --diagnose` against your transcripts in `~/.claude/projects/`
2. Parse `cc-cost --json` to identify the highest-impact leak
3. **Estimate dollars saved** from fixing it (not generic "improve cache hit rate" advice)
4. Walk you through the actual fix — editing your `CLAUDE.md`, restructuring shell commands, moving volatile content out of cached prefixes
5. Re-run `cc-cost` after the change to verify the leak is gone

## Triggers

Cost-watch activates on phrases like:

- "Why is my Claude bill so high?"
- "Analyze my Claude Code token usage"
- "Improve my cache hit rate"
- "Reduce Claude Code costs"
- "Diagnose this expensive session" (with or without a transcript path)
- "Run cc-cost on my project"

## Install

### Option A — one-line via the install script

```bash
curl -sL https://raw.githubusercontent.com/lob-labs/cost-watch/main/install.sh | bash
```

This:
- Installs `cc-cost` via `pipx` (or `pip --user` as fallback)
- Copies the skill to `~/.claude/skills/cost-watch/`
- Verifies the install with `cc-cost --help`

### Option B — manual

```bash
# 1. Install cc-cost
pipx install git+https://github.com/lob-labs/cc-cost

# 2. Drop the skill into your skills directory
mkdir -p ~/.claude/skills/cost-watch
cp SKILL.md ~/.claude/skills/cost-watch/SKILL.md
```

Restart Claude Code (or open a new session). The skill activates automatically on cost-related prompts.

## Example session

```
You:  why is my last Claude Code session so expensive?

Claude (cost-watch active):
   Total: $4.82 across 1 session, cache hit rate 12%
   Top offender: -home-mike-myproject-3f2a.jsonl — $4.82 (100%)
   Primary leak: cache hit rate 12% (target 80%+)
   Estimated savings if fixed: ~$3.20 (66% of the leak)

   The cache is cold because your CLAUDE.md interpolates
   `git rev-parse HEAD` at the top — that changes every commit
   and invalidates the cache prefix.

   Proposed fix: move the git SHA to the BOTTOM of CLAUDE.md
   so the static instructions cache. Apply now? [y/n]
```

## What `cc-cost` actually measures

| Metric | Why it matters |
| --- | --- |
| **cache_hit_rate** | Cache reads cost 10% of regular input. Going from 30% → 80% on input-heavy sessions can cut cost ~60%. |
| **avg output tokens/turn** | Output costs 5× input on Opus. Verbose preambles add up. |
| **Bash share of tool calls** | Each Bash call re-pays the system prompt. Chained `cmd1 && cmd2` is one prompt, two commands. |
| **top expensive turn** | A single $1+ turn usually = one bloated tool result fed back into context. Trim it. |

See [`cc_cost.py`](https://github.com/lob-labs/cc-cost/blob/main/cc_cost.py) for the exact pricing table and diagnostic thresholds.

## Examples

See [`examples/`](./examples/) for sample reports showing what cost-watch produces on real sessions.

## Uninstall

```bash
rm -rf ~/.claude/skills/cost-watch
pipx uninstall cc-cost  # if you also want to remove the analyzer
```

## License

MIT. PRs welcome — especially additional diagnostic playbooks and price-table updates.
