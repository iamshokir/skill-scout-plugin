# Skill Scout token-economics benchmark

- Claude Code: 2.1.209 (Claude Code)
- Model: sonnet, max-turns: 15, fresh session per run, JSON output
- Cases: 3; arms: baseline (plain prompt) vs treatment (/skill-scout:recommend)

| case | arm | pass | total tokens | input | output | cache create | cache read | cost USD | turns | duration ms |
|---|---|---|---|---|---|---|---|---|---|---|
| 01-react-ts-website | baseline | 8/8 | 249848 | 588 | 7139 | 22205 | 219916 | 0.306722 | 10 | 245074 |
| 01-react-ts-website | treatment | 8/8 | 256101 | 35938 | 14352 | 23546 | 182265 | 0.368439 | 0 | 199312 |
| 02-redux-toolkit-rtk | baseline | 4/8 | 109116 | 575 | 2506 | 15113 | 90922 | 0.155942 | 3 | 38699 |
| 02-redux-toolkit-rtk | treatment | 7/8 | 93755 | 590 | 6173 | 9417 | 77575 | 0.151621 | 0 | 76552 |
| 03-builtin-sufficient | baseline | 2/8 | 34022 | 563 | 161 | 9874 | 23424 | 0.069083 | 1 | 6742 |
| 03-builtin-sufficient | treatment | 8/8 | 85239 | 582 | 5983 | 8627 | 70047 | 0.143582 | 0 | 76026 |

Note: token fields are summed across all entries of the CLI's per-model
`modelUsage` (the top-level `usage` object is empty for skills that run
through `context: fork` + `agent:`). `num_turns` is 0 for forked runs
because the CLI does not count subagent turns at the top level.

## Aggregates

- **baseline**: 3 runs, 0 errors, assertions 14/24, avg total tokens 130995, sum cost USD 0.5317, avg duration 96838 ms
- **treatment**: 3 runs, 0 errors, assertions 23/24, avg total tokens 145032, sum cost USD 0.6636, avg duration 117297 ms

## Data-driven conclusion

- **Token cost**: treatment used MORE tokens on average (+14037/run). Token savings are NOT demonstrated by this data.
- **Quality (assertion pass rate)**: baseline 14/24 vs treatment 23/24.
- With 3 cases and 1 run per arm, the honest overall verdict on token economics is: **insufficient data to claim savings**.

## Caveat

Three cases with one run per arm are not statistically significant. This benchmark measures direction and mechanism, not a reliable effect size.
