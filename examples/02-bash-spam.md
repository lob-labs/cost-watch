# Example 2 — Bash spam, single-turn blowup

> Illustrative example. Numbers and session IDs are fabricated to demonstrate the format and shape of cost-watch output — they are not from a real billed session.

A scenario where the user asked Claude to "explore the repo." Claude made 84 Bash calls (mostly `ls`, `cat`, `grep`) and one `find /` that returned 200KB of paths, blowing up the next turn's input.

## Raw cc-cost output

```
$ cc-cost --top 1 --diagnose

=== 7d8e9f0a-1b2c-3d4e-5f6a-7b8c9d0e1f2a.jsonl ===
  model:           claude-opus-4-7
  turns:           23
  input tokens:      441,200
  output tokens:      28,840
  cache write:        38,000
  cache read:        311,400
  cache hit rate:        70.6%   (higher = cheaper)
  total cost USD:     $3.9821
  tool calls:
    Bash                           84
    Read                            6
  top 5 expensive turns (cost / output_tokens):
    $ 1.4900  out=  892t  "[{\"type\":\"text\",\"text\":\"Here are the matching files...\""
    $ 0.3120  out= 2104t  "..."
    $ 0.2880  out= 1932t  "..."
    $ 0.2410  out= 1601t  "..."
    $ 0.1980  out= 1420t  "..."

  Recommendations:
    1. Bash dominates (84/90 calls). Each Bash call re-pays the prompt — group
       commands with && or ; into one Bash call where practical, and pipe long
       output to a file then Read the relevant part.
    2. One turn cost $1.49 (37% of total). That's a single LLM round-trip.
       Investigate the top-expensive-turns output above — usually one massive
       tool result fed back into context.
```

## What cost-watch said

```
Total: $3.98 across 1 session, cache hit rate 71%
Top offender: 7d8e9f0a — $3.98 (100%)
Primary leak: single-turn blowup ($1.49 = 37% of session)
Estimated savings if fixed: ~$0.75 (50% of the bad turn)

Turn 11 cost $1.49. The tool_calls show a `find /` ran just before
it — that returned every file path on your system (~200KB), which got
fed back as input on the next turn at $15/MTok.

Two fixes:
  1. (this session) Already done — can't undo past turns.
  2. (going forward) Add to ~/.claude/CLAUDE.md:

       When exploring a repo, scope finds to the working tree:
       use `find . -type f -name '*.py'` not `find / ...`.
       Pipe long results to a file and Read the relevant slice.

Also: 84 Bash calls is high. Many of these were `ls` + `cat` pairs
that could have been one `Read` call (which is free of the system-prompt
re-pay tax that Bash incurs). Want me to add a guideline for that too?
```

## What the user adopted

The user added both guidelines to `~/.claude/CLAUDE.md`. A follow-up exploration session three days later:

```
$ cc-cost --top 1 --diagnose

=== <new session>.jsonl ===
  turns:           19
  cache hit rate:        82.1%
  total cost USD:     $0.8730
  tool calls:
    Read                           28
    Bash                           14
    Grep                            6

  Recommendations:
    1. No obvious inefficiencies. This session looks well-optimized.
```

$3.98 → $0.87 on a comparable repo-exploration task. The diagnose output now says "no obvious inefficiencies" — the right end state.
