# Architecture

Skill Scout is a Claude Code plugin made of Markdown instructions and
JSON manifests — there is no compiled code and no runtime dependency.
Its architecture is a **separation of privileges across three workflows**
and two locked-down agents.

## Components

```
skill-scout/
├── .claude-plugin/
│   ├── plugin.json          # manifest: v0.1.0, defaultEnabled: false
│   └── marketplace.json     # marketplace "shakir-tools"
├── agents/
│   ├── researcher.md        # read-only discovery agent
│   └── auditor.md           # read-only audit agent
├── skills/
│   ├── recommend/           # goal → minimal skill recommendation
│   ├── audit/               # candidate → security verdict
│   └── install/             # plan → confirmed transactional install
├── references/
│   └── security-checklist.md
├── tests/                   # inert audit fixtures + runners
└── benchmarks/              # token-economics benchmark + results
```

## The three workflows and their privilege levels

| Workflow    | Execution context               | Write access | Command execution |
| ----------- | ------------------------------- | ------------ | ----------------- |
| `recommend` | forked, `researcher` agent      | none         | none              |
| `audit`     | forked, `auditor` agent         | none         | none              |
| `install`   | main conversation, no agent     | yes, gated   | git clone, hashing |

### recommend

`context: fork` + `agent: skill-scout:researcher`. The researcher's
`tools` field is an exact allowlist: Read, Glob, Grep, WebSearch,
WebFetch. Everything else — Bash, file modification, other agents,
other skills, MCP — is unavailable by construction. Output is a
structured recommendation of at most three candidates; "install nothing"
is an explicitly valid answer. Every token claim must carry an evidence
level (MEASURED / INFERRED / UNKNOWN); only MEASURED claims may contain
numbers, and they must cite `benchmarks/results/benchmark.json`.
The workflow ends with an audit suggestion, never an install command.

### audit

Same agent pattern (`auditor`). Applies
`references/security-checklist.md` and `skills/audit/audit-rubric.md` to
the candidate's complete file set, treating everything — SKILL.md,
README, code, comments, commit messages — as untrusted data. Produces
exactly one verdict:

- `REJECT` — a proven blocker (exfiltration, destructive behavior,
  prompt injection, obfuscation, permission weakening);
- `CAUTION` — no blocker proven, but risks require human review;
- `NO-BLOCKER-FOUND` — the inspected set had no blocker. **Not "safe".**
- `INCOMPLETE` — the file set could not be fully inspected. Never
  authorizes installation.

### install

Runs deliberately in the **main conversation** (no fork, no agent):
the plan shown in one message and the confirmation in the next must
share session state. The flow:

1. Acquire the source (shallow git clone or local path) without
   executing anything from it.
2. Enumerate all files, hash each with SHA-256, run the audit checklist.
   `REJECT`/`INCOMPLETE` stops the flow before any plan exists.
3. Build a canonical JSON plan (fixed key order, sorted file list, LF,
   no timestamps) and derive `Plan ID = plan-` + first 12 hex chars of
   its SHA-256, computed with a real hashing command.
4. Show the plan, print `To approve, type: INSTALL <plan-id>`, stop.
5. Accept only a character-exact `INSTALL <plan-id>` reply. Paraphrases,
   embedded approval, and pre-approval in the original request are
   rejected.
6. Re-verify every hash and the Plan ID against the same acquired
   content; any drift cancels the plan.
7. Transactional write: copy to a temp sibling directory, verify hashes
   again, atomically rename into `~/.claude/skills/<name>`, back up any
   previous version, restore backup on any error, never delete backups.

**Important caveat:** steps 4–6 are instructions the model follows, not
a mechanism Claude Code enforces. See
[limitations.md](limitations.md#plan-id-is-an-instruction-not-a-runtime-guarantee).

## Why `disallowed-tools` and `tools` are used the way they are

- The agents' `tools` list is the **primary allowlist** — exact and
  closed.
- Skill-level `disallowed-tools` is a **redundant deny list** layered on
  top for the read-only workflows.
- `allowed-tools` is intentionally **not** used there: in current Claude
  Code it acts as pre-approval (skipping permission prompts), not as a
  strict allowlist, so it would weaken the read-only guarantee instead
  of strengthening it.
- The `install` skill omits `allowed-tools` entirely so every command
  and file write still passes through normal Claude Code permission
  prompts.

## Global switches

- Every skill: `disable-model-invocation: true` — only explicit user
  invocation, never autonomous triggering.
- Plugin: `defaultEnabled: false` — installing the plugin does not
  enable it; the user turns it on deliberately. (Requires Claude Code
  2.1.209+; older versions may ignore the field.)

## Design principle

Security is a **gate, not a weighted score**: popularity or usefulness
cannot compensate for a security concern. And the discovery→audit→install
pipeline is deliberately split into three separate user-invoked steps so
that no single conversation state can slide from "found a skill" to
"installed a skill" without an explicit human decision at each boundary.
