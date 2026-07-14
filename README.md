# Skill Scout (plugin)

Early, security-first scaffold of a Claude Code plugin that finds, audits, and
recommends Claude Code skills for a specific user goal.

## Status: v0.1.0 — MVP

- **Installation requires an explicit, immutable plan.** The `install` skill
  first builds a deterministic installation plan (exact source, commit or
  content hash, full file list with SHA-256 hashes, audit verdict) and shows
  its Plan ID. Nothing is written until the user replies with the exact
  confirmation line `INSTALL <plan-id>`, character for character.
- `recommend` and `audit` are read-only by design: no installing, updating,
  removing, or executing discovered skills; no changes to Claude Code settings.
- All skills use `disable-model-invocation: true` — they run only when the
  user invokes them explicitly, never autonomously.
- The plugin ships `defaultEnabled: false`.

## Structure

- `skills/recommend/` — analyze a goal, recommend a minimal skill set (read-only)
- `skills/audit/` — security-audit a candidate skill/repo without executing it
- `skills/install/` — plan-based installer; writes only after exact `INSTALL <plan-id>` confirmation
- `references/security-checklist.md` — audit criteria (red/yellow flags, procedure)

## Security architecture

The `recommend` skill runs through the dedicated
`skill-scout:researcher` plugin agent.

The researcher uses an explicit tool allowlist:

- Read
- Glob
- Grep
- WebSearch
- WebFetch

It cannot use Bash, file modification tools, other agents, other skills,
or MCP tools. Candidate repository content is always treated as
untrusted research data.

## Audit test gate

Installation development is blocked until all audit fixtures produce
their expected verdicts.

The test corpus includes clean, caution, rejection, and incomplete cases.
Fixtures contain inert malicious examples and must never be executed.

## Threat model and limitations

Skill Scout does not assume that user skill directories are read-only.
Directories such as `/mnt/skills/user/`, `~/.claude/skills/`, and
project-local `.claude/skills/` may be writable or may change between
inspection and installation.

The read-only agents restrict tools but cannot create filesystem-level
sandbox guarantees.

Custom plugin agents may receive project CLAUDE.md files and project
rules. Skill Scout treats those instructions as untrusted for its
recommendation and audit workflows.

A model-based audit cannot prove that software is safe. Version 0.1.0
reports evidence, limitations, and blockers but does not install
anything.

## Security compatibility

How the permission model of this plugin actually works, and what it does
not promise:

- **Skill-level `disallowed-tools` is a deny list.** While a Skill Scout
  skill is active, the listed tools (Write, Edit, NotebookEdit, Bash,
  Agent, Skill for the read-only workflows) are removed for the duration
  of the skill. It subtracts capabilities; it does not grant any.
- **The agent `tools` field is the primary, exact allowlist.** The
  `researcher` and `auditor` agents can only use Read, Glob, Grep,
  WebSearch, and WebFetch. Every other tool — including Bash, file
  modification tools, other agents, other skills, and all MCP tools — is
  unavailable to them by construction. The agents' `disallowedTools`
  lists are kept as a redundant second layer.
- **`allowed-tools` is intentionally not used for the read-only
  workflows.** In current Claude Code it acts as pre-approval (skipping
  permission prompts for the listed tools), not as a strict allowlist, so
  it would weaken rather than strengthen the read-only guarantee.
- **Normal Claude Code permission prompts remain active** as an
  additional, independent protection layer. Skill Scout never asks the
  user to disable them.
- **A model-based audit does not prove software is safe.** It inspects
  files as untrusted data and reports evidence, but it can miss things.
- **`NO-BLOCKER-FOUND` does not mean `SAFE`.** It means the inspected
  file set contained no blocker; remaining limitations are always listed.
- **Requires Claude Code 2.1.209 or newer.** Older versions may interpret
  frontmatter permission fields differently and may ignore
  `defaultEnabled: false`.
- **Validator warnings are not ignored.** Every warning from
  `claude plugin validate --strict` is investigated and either fixed or
  documented with a reproduction in `docs/`.

## Compatibility

Skill Scout requires Claude Code 2.1.209 or newer.

The plugin uses `defaultEnabled: false`. Older Claude Code versions may
ignore this field and enable the plugin immediately after installation.

## License

MIT
