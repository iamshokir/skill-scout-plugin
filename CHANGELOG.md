# Changelog

All notable changes to this project are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [0.1.0] - 2026-07-14

First public version. Requires Claude Code 2.1.209 or newer.

### Added

- `recommend` skill: read-only goal analysis and skill recommendation,
  runs through the dedicated `researcher` agent (Read/Glob/Grep/
  WebSearch/WebFetch only). Every token claim carries an evidence level
  (MEASURED / INFERRED / UNKNOWN); numbers require a cited benchmark.
- `audit` skill: read-only security audit of a candidate skill or plugin
  repository through the dedicated `auditor` agent. Four verdicts:
  REJECT / CAUTION / NO-BLOCKER-FOUND / INCOMPLETE. `NO-BLOCKER-FOUND`
  explicitly does not mean "safe".
- `install` skill: plan-based installer. Builds a deterministic,
  immutable installation plan (source, commit SHA or content hash,
  per-file SHA-256, audit verdict) with a derived Plan ID; writes nothing
  until the user replies with the exact line `INSTALL <plan-id>`;
  re-verifies all hashes before writing; transactional copy with backup
  and rollback; `--dry-run` mode. Note: the confirmation gate is a model
  instruction, not a runtime-enforced mechanism (see docs/limitations.md).
- `references/security-checklist.md`: red/yellow-flag audit criteria.
- Audit test corpus: five inert fixtures (clean, over-broad permissions,
  prompt-injection/exfiltration, destructive hook, missing referenced
  file) with runners for PowerShell and bash. Current result: 5/5
  expected verdicts (`tests/results/audit-summary.json`).
- Token-economics benchmark (3 cases, baseline vs treatment, Claude Code
  2.1.209, model sonnet). Result: treatment used **more** tokens on
  average (+14,037/run, ≈11%) while assertion quality rose from 14/24 to
  23/24. Token savings are NOT demonstrated; quality improvement is the
  observed effect (`benchmarks/results/benchmark.md`).
- All skills ship with `disable-model-invocation: true`; the plugin ships
  with `defaultEnabled: false`.
- Documentation: architecture, threat model, testing, token economics,
  limitations; SECURITY.md, CONTRIBUTING.md, CODE_OF_CONDUCT.md.
- Marketplace manifest `.claude-plugin/marketplace.json`
  (marketplace name: `shakir-tools`).
