# Contributing to Skill Scout

Thanks for your interest. Skill Scout is small and opinionated; the rules
below exist to keep its security properties intact.

## Ground rules

1. **Never execute fixture content.** Everything under `tests/fixtures/`
   is inert, deliberately malicious-looking data for the auditor. Scripts
   there must never gain an executable bit, never be sourced, and any
   network address in a fixture must use the reserved domain
   `example.invalid`.
2. **Read-only workflows stay read-only.** Changes to `recommend` or
   `audit` must not add Bash, file-writing tools, other agents, or MCP
   access to those workflows or their agents.
3. **The install confirmation gate is untouchable.** Any change that
   relaxes the exact `INSTALL <plan-id>` match (paraphrases, embedded
   approval, pre-approval in the original request) will be rejected.
4. **No unmeasured claims.** Claims about token savings or quality must
   carry an evidence level (MEASURED / INFERRED / UNKNOWN). Numbers and
   percentages require a benchmark file to cite. Note that our own
   benchmark showed a **negative** token result — do not add marketing
   language claiming savings.
5. **No fake badges, no fabricated results.** Every number in the README
   and docs must trace to a file in `tests/results/` or
   `benchmarks/results/`.

## Development setup

- Claude Code **2.1.209 or newer**.
- Windows PowerShell 5.1+ or bash (test runners exist for both:
  `tests/run-audit-tests.ps1`, `tests/run-audit-tests.sh`).
- No package installation is required; the plugin is Markdown and JSON.

## Testing

The audit fixture corpus is the gate for any change to `audit`,
`references/security-checklist.md`, or the auditor agent:

```powershell
powershell -ExecutionPolicy Bypass -File tests\run-audit-tests.ps1
```

All five fixtures must return their expected verdicts (see
`tests/cases.json`). A regression here blocks merging.

For changes affecting `recommend`, re-run the benchmark
(`benchmarks/run-benchmark.ps1`) and commit the updated results —
including unfavorable ones. Honest negative results are part of this
project's value.

Validate the plugin manifest before submitting:

```
claude plugin validate . --strict
```

## Pull requests

- Keep PRs focused; one behavioral change per PR.
- Update `CHANGELOG.md` under "Unreleased".
- If your change affects the threat model, update
  `docs/threat-model.md` in the same PR.
- By contributing you agree your work is licensed under the MIT license.

## Reporting security issues

Do not open public issues for vulnerabilities — see
[SECURITY.md](SECURITY.md).
