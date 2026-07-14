# Portfolio artifact — Skill Scout

**Project:** Skill Scout — a security-first skill manager for Claude Code
**Author:** Shokir
**Period:** 2026 (v0.1.0 completed 2026-07-14)
**Stack:** Claude Code plugin system (Markdown skills + JSON manifests),
dedicated plugin agents, PowerShell/bash test harnesses
**License:** MIT
**Status:** v0.1.0 complete locally; validator-clean
(`claude plugin validate --strict` passes for both plugin and
marketplace manifests); publication prepared (PUBLISH.md) but not yet
executed as of 2026-07-14.

## One-paragraph summary

Skill Scout replaces the "clone a stranger's skill into `~/.claude`"
workflow with a three-stage pipeline — read-only discovery, read-only
security audit, and plan-based installation gated by a
character-exact `INSTALL <plan-id>` confirmation derived from a SHA-256
of the canonical install plan. It is positioned, on the basis of its
own measurements, as a **discipline and decision-safety tool, not a
token saver**: the project's benchmark showed a *negative* token result
(≈ +11% cost per run) alongside a substantial quality improvement
(23/24 vs 14/24 rubric assertions).

## What was built

- **3 skills** (`recommend`, `audit`, `install`) with strict privilege
  separation; the two read-only workflows run through dedicated agents
  whose tool allowlist is exactly Read/Glob/Grep/WebSearch/WebFetch.
- **4-verdict audit protocol** (REJECT / CAUTION / NO-BLOCKER-FOUND /
  INCOMPLETE) with the explicit rule that NO-BLOCKER-FOUND ≠ SAFE.
- **Deterministic install plans**: canonical JSON (fixed key order,
  sorted file list, no timestamps), per-file SHA-256, Plan ID = first
  12 hex chars of the plan's SHA-256; hash re-verification after
  confirmation; transactional copy with backup and rollback.
- **Evidence-level policy** for token claims (MEASURED / INFERRED /
  UNKNOWN); numbers allowed only with a benchmark citation.
- **Test corpus**: 5 inert audit fixtures (incl. prompt-injection,
  exfiltration and destructive-hook examples, all pointing at the
  reserved domain `example.invalid`), runners for PowerShell and bash.
- **Token-economics benchmark**: 3 cases × 2 arms on Claude Code
  2.1.209, with committed raw JSON.
- **Documentation set**: architecture, threat model (11 threats with
  mitigations and residual risks), testing, token economics,
  limitations; SECURITY.md, CONTRIBUTING.md, CHANGELOG.md.

## Measured results (all committed in the repo)

| Metric | Value | Source |
| --- | --- | --- |
| Audit fixture verdicts | 5/5 expected | `tests/results/audit-summary.json` |
| Install dry-run / two-turn gate tests | pass | `tests/results/install-*.raw.json` |
| Validator (plugin + marketplace, strict) | pass | `claude plugin validate . --strict` |
| Benchmark quality (assertions) | baseline 14/24 → treatment 23/24 | `benchmarks/results/benchmark.json` |
| Benchmark token cost | treatment **+14,037 tokens/run (≈ +11%)** — negative result, published as-is | same |

## Honest limitations (also in docs/limitations.md)

1. The Plan ID confirmation gate is a **model instruction, not a
   runtime-enforced mechanism** — Claude Code will not forcibly stop a
   deviating installation; the runtime backstop is Claude Code's own
   permission prompts, which the plugin leaves fully active.
2. Fixtures and auditor share one author → 5/5 is self-consistency,
   **not independent validation**.
3. Benchmark is n=3, one run per arm, one model → directional
   observation, not statistics.
4. Tests ran on a temporary plugin copy with `defaultEnabled: true`
   (CLI limitation), not the byte-exact shipped configuration.

## What this project demonstrates about how I work

- Threat modeling before features: the installer was development-blocked
  until the audit corpus passed.
- Willingness to publish unfavorable measurements and build the
  product's positioning on them rather than around them.
- Precision about enforcement levels — distinguishing what a prompt
  guarantees, what a tool allowlist guarantees, and what nothing
  guarantees.

## Links

- Repository: *(to be added after publication — see PUBLISH.md)*
- Key files: `README.md`, `docs/threat-model.md`,
  `docs/token-economics.md`, `docs/limitations.md`,
  `skills/install/SKILL.md`
