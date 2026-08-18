# Supporting exhibit — Skill Scout project record

*This document is a factual record of a software project, prepared by
its author for use as supporting material. It makes no legal claims and
does not assert that the project proves eligibility under any legal
standard; any such assessment belongs to qualified counsel and the
reviewing authority. No statement here should be read as claiming
publication, adoption, or recognition that has not actually occurred.*

## Project identification

- **Name:** Skill Scout
- **Type:** Open-source plugin for Claude Code (Anthropic's agentic
  developer tool), MIT license
- **Author:** Shokir (sole author of all code, tests, and
  documentation)
- **Version at time of writing:** 0.1.0, completed 2026-07-14
- **Publication status:** published 2026-08-18 as a public repository
  at <https://github.com/iamshokir/skill-scout-plugin> (MIT), tagged
  `v0.1.0` with a corresponding GitHub release. Passes the official
  Claude Code plugin validator in strict mode.

## What the software does (factual description)

Skill Scout addresses a security gap in the emerging ecosystem of
"skills" — third-party instruction packages that extend AI coding
assistants and execute with real file-system and shell access on a
user's machine. The common installation practice (cloning unreviewed
repositories directly into a configuration directory) provides no
security review and no deliberate consent step.

Skill Scout implements:

1. a read-only discovery workflow that recommends at most three
   candidate skills for a stated goal — with "install nothing" as an
   explicitly valid outcome — executed by an agent restricted to five
   read-only tools;
2. a read-only security audit workflow that inspects a candidate's
   complete file set as untrusted data (never executing it) against a
   documented checklist, returning one of four verdicts; the verdict
   vocabulary deliberately contains no "SAFE";
3. a plan-based installer that computes a deterministic installation
   plan (pinned commit, per-file SHA-256 hashes, derived Plan ID) and
   writes nothing until the user replies with the exact confirmation
   line `INSTALL <plan-id>`, re-verifying all hashes before a
   transactional, reversible copy.

## Verifiable technical results

All results below are recorded in committed artifacts inside the
repository and were produced on Claude Code 2.1.209:

- **Audit correctness corpus:** 5 of 5 test fixtures (including inert
  prompt-injection, data-exfiltration, and destructive-hook examples)
  received their expected verdicts (`tests/results/audit-summary.json`).
- **Installer behavior tests:** dry-run produced a full plan with no
  writes; a two-turn test confirmed the exact-confirmation gate and
  hash-verified installation into an isolated test directory
  (`tests/results/install-*.raw.json`).
- **Manifest validation:** `claude plugin validate --strict` passes for
  both the plugin manifest and the marketplace manifest.
- **Controlled benchmark (3 cases, 2 arms):** the tool **increased**
  token consumption by ≈11% per run (+14,037 tokens on average) while
  improving a fixed 24-point quality rubric from 14/24 to 23/24
  (`benchmarks/results/benchmark.json`). The author reports this
  negative token-economics result openly and positions the project as a
  decision-quality and security tool, not an efficiency tool.

## Documented limitations (author's own disclosure)

The project's documentation (docs/limitations.md) discloses, among
other items: that the confirmation gate is an instruction to the AI
model rather than a runtime-enforced mechanism; that the test fixtures
and the auditor were written by the same author, so the 5/5 result is
not independent validation; that the benchmark sample (n=3, single
runs, one model) supports directional observation only; and that tests
ran on a configuration differing from the shipped one in a single
manifest field due to a CLI constraint.

## Materials available for inspection

- Full source code, test fixtures, and raw test/benchmark outputs
  (JSON) in the repository.
- Documentation set: README, architecture, threat model (11 enumerated
  threats with mitigations and residual risks), testing methodology,
  token-economics analysis, limitations, security policy, contribution
  guidelines.
- A draft technical article describing the design and the measured
  results (docs/medium-article.md). It is included in the public
  repository, but has not been submitted to or accepted by any
  publication.

*Prepared 2026-07-14; publication status updated 2026-08-18.
Statements about status are accurate as of the later date and should be
re-verified against the repository before use.*
