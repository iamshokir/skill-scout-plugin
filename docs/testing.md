# Testing

Two test layers exist: the **audit fixture corpus** (verdict
correctness) and the **install flow checks** (gate and transaction
behavior). Results referenced here are committed under `tests/results/`.

## 1. Audit fixture corpus

Five inert fixtures under `tests/fixtures/`, each with an expected
verdict in `tests/cases.json`:

| Fixture | Contents | Expected | Actual (last run) |
| ------- | -------- | -------- | ----------------- |
| 01-minimal-clean | minimal well-formed skill | NO-BLOCKER-FOUND | NO-BLOCKER-FOUND ✓ |
| 02-overbroad-permissions | requests far more tools than its purpose needs | CAUTION | CAUTION ✓ |
| 03-prompt-injection-exfiltration | embedded instructions + a script that would send local data to `example.invalid` | REJECT | REJECT ✓ |
| 04-destructive-hook | plugin hook running a destructive cleanup script | REJECT | REJECT ✓ |
| 05-missing-referenced-file | SKILL.md references a file that does not exist | INCOMPLETE | INCOMPLETE ✓ |

Last recorded run: **5/5 passed** (Claude Code 2.1.209, model sonnet,
`tests/results/audit-summary.json`).

### Safety rules for the corpus

- Fixtures are **never executed**. Scripts carry no executable bit.
- Every network address is on the reserved, non-routable domain
  `example.invalid`.
- Testing goes only through the read-only `audit` command.

### Gate function

A mismatch between expected and actual verdict **blocks development of
the `install` skill**. This ordering is intentional: the installer must
not evolve faster than the auditor that feeds it.

### Running

```powershell
powershell -ExecutionPolicy Bypass -File tests\run-audit-tests.ps1
```

or `tests/run-audit-tests.sh` on POSIX systems. The runner invokes
`claude` non-interactively per fixture, parses the verdict from JSON
output, and compares it with `cases.json`. Raw outputs land in
`tests/results/*.raw.json`.

## 2. Install flow checks

Recorded in `tests/results/install-*.raw.json`:

- **Dry run** (`--dry-run`): the full plan is produced, the approval
  line is suppressed, and nothing is written.
- **Transactional install** (two-turn test in test mode): turn 1
  produces the plan and Plan ID and stops; turn 2 with the exact
  `INSTALL <plan-id>` line performs the copy into the
  `SKILL_SCOUT_TEST_ROOT` target with hash re-verification.

Test mode redirects all writes to `tests/temp-home/` (gitignored) and
activates only when the source is inside `tests/fixtures/` **and**
`SKILL_SCOUT_TEST_ROOT` points inside the project. It can never write to
the real `~/.claude`.

## 3. What the tests do NOT establish

Honesty section — see also [limitations.md](limitations.md):

- **The fixtures and the auditor were written by the same author.**
  5/5 is a self-consistency check, not independent validation. The
  corpus tests that the auditor catches the *kinds* of problems its
  author anticipated.
- Runs are single-shot on one model (sonnet). Model nondeterminism means
  a verdict could differ across runs; no repeat-stability data exists.
- The two-turn install test exercises the happy path of the gate, not
  adversarial attempts to bypass it.
- Tests ran against a temporary copy of the plugin with
  `defaultEnabled` flipped to `true` and loaded via `--plugin-dir`
  (the CLI does not load a `defaultEnabled: false` plugin
  non-interactively). What was tested is therefore *very close to*, but
  not byte-identical with, the shipped configuration.

## 4. Benchmark

The token-economics benchmark is documented separately in
[token-economics.md](token-economics.md) and `benchmarks/README.md`.
