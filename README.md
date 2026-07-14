# Skill Scout (plugin)

Early, security-first scaffold of a Claude Code plugin that finds, audits, and
recommends Claude Code skills for a specific user goal.

## Status: v0.1.0 — scaffold only

- **Installation is intentionally disabled.** The `install` skill is a stub: it
  does not accept repository URLs or skill names, and will only ever act on an
  audited, immutable installation plan (Plan ID) via explicit user invocation
  in a future version.
- `recommend` and `audit` are read-only by design: no installing, updating,
  removing, or executing discovered skills; no changes to Claude Code settings.
- All skills use `disable-model-invocation: true` — they run only when the
  user invokes them explicitly, never autonomously.
- The plugin ships `defaultEnabled: false`.

## Structure

- `skills/recommend/` — analyze a goal, recommend a minimal skill set (read-only)
- `skills/audit/` — security-audit a candidate skill/repo without executing it
- `skills/install/` — stub; installation not implemented yet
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

## Compatibility

Skill Scout requires Claude Code 2.1.154 or newer.

The plugin uses `defaultEnabled: false`. Older Claude Code versions may
ignore this field and enable the plugin immediately after installation.

Installation is not implemented in version 0.1.0.

## License

MIT
