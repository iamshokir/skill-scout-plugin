# Token-economics benchmark

Measures whether `/skill-scout:recommend` changes answer quality and token
cost compared to asking Claude Code the same question directly.

## Method

For every case in `cases.json` the runner executes two arms:

- **baseline** — the goal text as a plain prompt, no Skill Scout;
- **treatment** — the same goal via `/skill-scout:recommend`, with the
  plugin loaded through `--plugin-dir` (a temporary copy with
  `defaultEnabled` flipped to `true`; the repository itself is never
  modified).

Both arms use the same model, the same `--max-turns`, a fresh session,
`--output-format json`, and `--no-session-persistence`.

Collected per run (real fields from the CLI JSON result):

`input_tokens`, `output_tokens`, `cache_creation_input_tokens`,
`cache_read_input_tokens`, computed total, `duration_ms`, `num_turns`,
the result text, and pass/fail for the eight assertions listed in
`cases.json` (identical keyword heuristics for both arms).

## Run

```powershell
powershell -ExecutionPolicy Bypass -File benchmarks\run-benchmark.ps1
```

Outputs: `results/benchmark.json` (raw + aggregates) and
`results/benchmark.md` (summary table).

## Honest limitations

- Three cases with one run per arm are **not statistically significant**.
  The benchmark measures direction and mechanism, not a reliable effect
  size. If the numbers do not show savings, the correct conclusion is
  "insufficient data" or "no savings demonstrated" — not a percentage.
- Assertion checks are keyword heuristics, an approximation of a human
  rubric. They are applied identically to both arms, so the *comparison*
  is meaningful even where individual checks are imperfect.
- The treatment arm pays the plugin's context cost (skill instructions,
  agent definitions). Whether that overhead buys better decisions is
  exactly what the assertions try to capture.
