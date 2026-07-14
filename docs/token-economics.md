# Token economics

## The headline result, stated plainly

**Skill Scout does not save tokens. In our benchmark it cost more.**

The treatment arm (`/skill-scout:recommend`) used on average **+14,037
tokens per run (≈ +11%)** compared to asking Claude Code the same
question directly. What it bought was decision quality: **23/24
rubric assertions passed versus 14/24** for the baseline.

Skill Scout is therefore positioned as a **discipline and
decision-safety tool, not a token saver**. Anywhere you see a token-
savings claim about this project, treat it as wrong.

## Setup

- Claude Code 2.1.209, model `sonnet`, `--max-turns 15`, fresh session
  per run, JSON output, no session persistence.
- 3 cases × 2 arms, **one run per arm** (n=3 per arm total).
- Baseline: the goal as a plain prompt. Treatment: the same goal via
  `/skill-scout:recommend`, plugin loaded through `--plugin-dir` from a
  temporary copy with `defaultEnabled` flipped to `true` (the repo
  itself is never modified — but see the caveat below).
- Quality: 8 keyword-heuristic assertions per case (goal parsed, ≤3
  candidates, "install nothing" considered, security considered, no
  unfounded percentages, mechanism explained, costs considered, next
  action is audit-not-install), applied identically to both arms.
- Token fields are summed across the CLI's per-model `modelUsage`
  entries, because the top-level `usage` object is empty for skills that
  run through `context: fork` + `agent:`.

## Per-case results

Source: `benchmarks/results/benchmark.md` / `benchmark.json`.

| case | arm | assertions | total tokens | cost USD | duration ms |
|---|---|---|---|---|---|
| 01-react-ts-website | baseline | 8/8 | 249,848 | 0.3067 | 245,074 |
| 01-react-ts-website | treatment | 8/8 | 256,101 | 0.3684 | 199,312 |
| 02-redux-toolkit-rtk | baseline | 4/8 | 109,116 | 0.1559 | 38,699 |
| 02-redux-toolkit-rtk | treatment | 7/8 | 93,755 | 0.1516 | 76,552 |
| 03-builtin-sufficient | baseline | 2/8 | 34,022 | 0.0691 | 6,742 |
| 03-builtin-sufficient | treatment | 8/8 | 85,239 | 0.1436 | 76,026 |

Aggregates:

| arm | assertions | avg total tokens | sum cost USD | avg duration |
|---|---|---|---|---|
| baseline | 14/24 | 130,995 | 0.5317 | 96.8 s |
| treatment | 23/24 | 145,032 | 0.6636 | 117.3 s |

## Reading the data honestly

- **Token cost.** Treatment averaged +14,037 tokens (+10.7%) and
  +$0.132 total across three runs. Two of three cases cost more; case
  02 cost slightly less. With n=3 the honest verdict on token economics
  is **insufficient data to claim savings — and the observed direction
  is negative**.
- **Quality.** The interesting case is 03 ("built-in capabilities are
  sufficient"): the baseline answered in one 415-character turn and
  failed 6/8 checks; the treatment correctly analyzed the goal,
  considered installing nothing, and passed 8/8. The structured workflow
  paid tokens to *not* recommend an unnecessary skill. Case 02 shows the
  same pattern (4/8 → 7/8).
- **Where the extra tokens go.** The treatment pays the plugin's fixed
  context cost — skill instructions, agent definition, scoring rubric —
  on every invocation. That overhead is the price of the discipline; the
  benchmark exists to check whether the discipline is worth it, and on
  quality the answer in this small sample was yes.

## Limitations of this benchmark

(Repeated in [limitations.md](limitations.md), because they matter.)

- n=3 cases, **one run per arm, no repeats, one model**. This is a
  directional observation, not statistics. No variance, no confidence
  intervals, no significance.
- The assertion rubric is keyword heuristics written by the same author
  who wrote the plugin — the comparison between arms is symmetric, but
  the rubric itself is not independently validated and plausibly favors
  the structured output format that the plugin itself prescribes.
- The benchmark ran against a temporary copy of the plugin with
  `defaultEnabled: true`; the shipped configuration
  (`defaultEnabled: false`) was not what was literally loaded.
- Cost/duration differences include model nondeterminism and cache
  effects visible in the wide per-case spread.

## Policy consequence inside the plugin

Because of this result, the `recommend` skill is required to label every
token claim with an evidence level (MEASURED / INFERRED / UNKNOWN) and
may state numbers only at MEASURED level with a citation. Skill Scout's
own honest self-description at MEASURED level is: *negative token
effect, positive quality effect, small sample.*
