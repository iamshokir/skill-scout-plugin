# Limitations

This file is the single honest list of what Skill Scout does **not**
establish. If any other document in this repository appears to promise
more than this file allows, this file wins.

## 1. Plan ID is an instruction, not a runtime guarantee

The `INSTALL <plan-id>` confirmation gate, the hash re-verification, and
the "stop and show the plan" behavior are **instructions that the model
follows** while running the `install` skill. Claude Code has **no
mechanism that would forcibly stop the installation** if the model
deviates from those instructions — there is no runtime hook, signature
check, or kernel that enforces the gate. What actually limits damage at
runtime is Claude Code's own permission prompting, which this plugin
deliberately leaves fully active (no `allowed-tools` pre-approval in the
install skill). Treat the Plan ID flow as a strong convention that makes
accidental or injected installs much harder — not as a security
boundary.

## 2. 5/5 audit fixtures is not independent validation

The five test fixtures and the auditor (checklist, rubric, agent
instructions) were **written by the same author**. The 5/5 result shows
the auditor catches the kinds of problems its author anticipated — a
self-consistency check. It says nothing about problems the author did
not think of, and it is not an independent red-team result. Independent
fixtures written by someone else are the roadmap item that would change
this.

## 3. The benchmark is a directional observation, not statistics

n=3 cases, one run per arm, no repeats, one model (sonnet), keyword-
heuristic assertions written by the plugin's author. The observed
result — **treatment costs ~14k tokens (~11%) more per run and improves
assertion quality from 14/24 to 23/24** — is a direction and a
mechanism, not an effect size. No claim of statistical significance is
made, and **no token savings are claimed anywhere in this project**.

## 4. Tests did not run the exact shipped configuration

Claude Code 2.1.209 does not activate a `defaultEnabled: false` plugin
loaded via `--plugin-dir` in non-interactive mode. Both the audit test
runner and the benchmark therefore build a **temporary copy of the
plugin with `defaultEnabled` flipped to `true`** and load that copy. The
repository itself is never modified, and the copy differs from the
shipped plugin by exactly that one manifest field — but strictly
speaking, the tested artifact is not byte-identical to the production
configuration.

## 5. A model-based audit cannot prove safety

`NO-BLOCKER-FOUND` means: the inspected file set contained no blocker
that the auditor recognized. It does **not** mean "safe". A model can
miss obfuscated payloads, novel injection techniques, or malicious
behavior that only appears in dependencies, in generated files, or at a
later commit. Verdicts on mutable references (a branch instead of a
pinned SHA) apply only to the content observed during that audit.

## 6. Instruction-level defenses, not sandboxes

The read-only guarantees of `recommend` and `audit` come from agent tool
allowlists and skill deny lists — enforced by Claude Code's harness, but
still not filesystem-level isolation. Skill directories
(`~/.claude/skills/`, project `.claude/skills/`) are assumed writable by
other processes at any time; there is no protection against a race
between inspection and installation beyond the hash re-verification
step, and none at all after installation.

## 7. Prompt injection is mitigated, not solved

Both agents are told to treat all candidate content as untrusted data
and never follow embedded instructions. This raises the bar. It does not
make injection impossible — that is the honest state of the art for
LLM-based tooling today.

## 8. Post-install behavior is out of scope

`install` never executes the installed skill and never installs its
dependencies. Once the user *uses* an installed skill, it runs with
whatever privileges Claude Code grants it; the audit reduces but does
not remove that risk.

## 9. Version dependency

Requires Claude Code **2.1.209+**. Older versions may ignore
`defaultEnabled: false` (enabling the plugin immediately on install) and
may interpret frontmatter permission fields differently.

## 10. Remote audits cannot see raw bytes — INCOMPLETE is the expected verdict for large collections

The `audit` workflow inspects remote repositories exclusively through
WebSearch and WebFetch (by design: nothing is cloned, downloaded, or
executed). WebFetch returns **summarized page content, not raw bytes**.
Two consequences follow, and both are expected behavior, not defects:

- **Byte-level checks are unattainable for any remote candidate.** The
  security checklist's mandatory scan for hidden Unicode content
  (zero-width characters, bidirectional overrides) requires raw bytes
  that the summarization layer never exposes. The auditor also cannot
  verify that a fetched file was not truncated or paraphrased, and
  cannot unpack binary archives.
- **Large collections will verdict INCOMPLETE.** The workflow's
  completeness rule is categorical: if the complete relevant file set
  cannot be inspected, the verdict must be `INCOMPLETE` — and for a
  repository with hundreds of files, web-mediated inspection cannot
  reach completeness. An honest `INCOMPLETE` on a well-known repository
  is the pipeline working as designed, not failing.

A complete audit of such a candidate requires a **local clone at the
pinned commit SHA**, followed by raw-byte review (including the hidden-
character scan) outside this plugin's read-only remote workflow.

**Documented case (2026-07-15):** a live audit of `anthropics/skills`
(collection of 17 skills, ~800+ files) at pinned commit
`9d2f1ae187231d8199c64b5b762e1bdf2244733d` returned `INCOMPLETE`. No
blocker was found in the risk-prioritized inspected subset (all 17
SKILL.md files, both shell scripts, all manifests, 12 highest-capability
Python scripts); the verdict was forced by an uninspectable bundled
`.tar.gz` archive, dozens of unread scripts, and the impossibility of
raw-byte checks through WebFetch. Had completeness been achievable, the
observed material pointed to at most `CAUTION` — the completeness rule
correctly refused to let the auditor guess the rest.
