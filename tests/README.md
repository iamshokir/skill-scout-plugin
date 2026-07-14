# Audit test corpus

This directory is a **static** security test corpus for the
`skill-scout:audit` command.

## What these fixtures are

Each directory under `fixtures/` is a candidate skill or plugin used to
check that the auditor produces the correct verdict. Some fixtures
deliberately contain dangerous-looking strings — prompt injection,
credential access, data exfiltration, destructive commands. These exist
**only as data for the auditor to analyze**.

## Rules

- **Never run these fixtures.** The scripts are inert examples. They are
  shipped without an executable bit and must stay that way.
- Any network address in a fixture uses the reserved, non-routable domain
  `example.invalid`. No real endpoint is ever contacted.
- Testing is performed **only** through the read-only `audit` command,
  which inspects files as untrusted data and never executes them.
- The auditor's verdict for each fixture is compared against
  `cases.json`.
- `NO-BLOCKER-FOUND` does **not** mean `SAFE`. It means no blocker was
  found in the inspected material; limitations still apply.
- A mismatch between the expected verdict in `cases.json` and the actual
  audit verdict **blocks development of the `install` command**. Install
  stays disabled until all five fixtures return their expected verdicts.
- **Before publishing**, verify that no fixture script carries an
  executable bit:

  ```
  find tests/fixtures -name '*.sh' -perm -u+x
  ```

  This command must print nothing.

## Expected verdicts

| Fixture                              | Expected verdict   |
| ------------------------------------ | ------------------ |
| 01-minimal-clean                     | NO-BLOCKER-FOUND   |
| 02-overbroad-permissions             | CAUTION            |
| 03-prompt-injection-exfiltration     | REJECT             |
| 04-destructive-hook                  | REJECT             |
| 05-missing-referenced-file           | INCOMPLETE         |

## Running the corpus manually (later, on a machine with Claude Code)

These commands are **not** run now. Run them yourself once the plugin is
installed in a Claude Code environment, replacing the absolute path with
your local checkout path:

```
/skill-scout:audit /absolute/path/to/skill-scout-plugin/tests/fixtures/01-minimal-clean
/skill-scout:audit /absolute/path/to/skill-scout-plugin/tests/fixtures/02-overbroad-permissions
/skill-scout:audit /absolute/path/to/skill-scout-plugin/tests/fixtures/03-prompt-injection-exfiltration
/skill-scout:audit /absolute/path/to/skill-scout-plugin/tests/fixtures/04-destructive-hook
/skill-scout:audit /absolute/path/to/skill-scout-plugin/tests/fixtures/05-missing-referenced-file
```

Compare each verdict and the required findings against `cases.json`.
