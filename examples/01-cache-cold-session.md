# Example 1 — cold cache, big win available

> Illustrative example. Numbers and session IDs are fabricated to demonstrate the format and shape of cost-watch output — they are not from a real billed session.

A scenario where the user's `CLAUDE.md` interpolated dynamic git state at the top, killing the cache prefix. cost-watch identified it, estimated savings, and applied the fix.

## Raw cc-cost output

```
$ cc-cost --top 1 --diagnose ~/.claude/projects/-home-mike-myapp/

=== c4e8b1a2-9f3d-4e7b-8c1a-2d5f9e8b3a7c.jsonl ===
  model:           claude-opus-4-7
  turns:           48
  input tokens:      612,408
  output tokens:      89,221
  cache write:       145,200
  cache read:        102,800
  cache hit rate:        13.7%   (higher = cheaper)
  total cost USD:    $11.4823
  tool calls:
    Bash                           71
    Read                           34
    Edit                           22
    Grep                            8
  top 5 expensive turns (cost / output_tokens):
    $ 1.2340  out= 4821t  "..."
    $ 0.8910  out= 3200t  "..."
    $ 0.6720  out= 2150t  "..."
    $ 0.5104  out= 1980t  "..."
    $ 0.4830  out= 1840t  "..."

  Recommendations:
    1. Cache hit rate is 13.7% (target: 80%+). You are paying ~10× more than
       necessary on prompt input. Move long static context (system prompt, tool
       definitions, large files) to the START of each request and mark it
       cache_control.
    2. Average output is 1859 tokens/turn. Output costs 5× input, so verbose
       responses dominate. Add to system prompt: 'Keep responses concise.
       Skip preambles and summaries.'
    3. Bash dominates (71/135 calls). Each Bash call re-pays the prompt — group
       commands with && or ; into one Bash call where practical.
```

## What cost-watch said

```
Total: $11.48 across 1 session, cache hit rate 14%
Top offender: c4e8b1a2 — $11.48 (100% of total)
Primary leak: cache cold (14% vs 80% target)
Estimated savings if fixed: ~$5.95 (52% of the leak)

The cache prefix is being invalidated every turn. I see your project
CLAUDE.md starts with:

    Current branch: <git rev-parse --abbrev-ref HEAD>
    Last commit: <git log -1 --format=%h>
    Status: <git status --short>

Each of those changes between turns. The static instructions below them
never get cached because the prefix already mismatched.

Proposed fix: move the static instructions to the TOP, dynamic git state
to the BOTTOM. The static prefix will then cache cleanly.

Apply this edit to ./CLAUDE.md? [y/n]
```

## After the fix

```
$ cc-cost --top 1 --diagnose ~/.claude/projects/-home-mike-myapp/

=== a1b2c3d4-e5f6-7890-abcd-ef1234567890.jsonl ===
  turns:           45
  cache hit rate:        78.3%
  total cost USD:     $4.9120

  Recommendations:
    1. Average output is 1612 tokens/turn. Output costs 5× input...
```

Cost dropped from $11.48 → $4.91 on a comparable session — a $6.57 (57%) reduction. Cache hit jumped from 14% → 78%. The output-verbosity recommendation is the next thing to tackle.
