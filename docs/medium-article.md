# Building Skill Scout: A Security-First Skill Manager for Claude Code

*Draft for publication. All numbers below come from committed artifacts
in the project repository (`tests/results/`, `benchmarks/results/`);
nothing is projected or extrapolated.*

---

Claude Code skills are a quietly radical distribution format: a Markdown
file with frontmatter that anyone can publish, and that runs with real
tool access — file writes, shell commands, network — on your machine.
The ecosystem around them grew the way these ecosystems always grow:
awesome-lists, "just clone it into `~/.claude/skills/`", stars as a
proxy for trust.

I built **Skill Scout**, a Claude Code plugin that replaces that one
careless step with a pipeline: *discover → audit → plan → explicit
confirmation*. This article describes how it works, what testing did
and did not show, and one result I want to put front and center because
most write-ups would bury it:

**Skill Scout does not save tokens. In my benchmark it cost about 11%
more per run. What it improved was the quality of the decision — 23/24
rubric checks passed versus 14/24 without it.** It is a discipline
tool, not an efficiency tool, and I think that framing is the honest
one for most "let the model manage the model" tooling right now.

## The problem with one-step installs

Installing a third-party skill today conflates three decisions that
deserve to be separate:

1. *Is this skill even the right tool for my goal?* Skills cost context
   every time they trigger. An unnecessary skill is a permanent tax.
2. *Is this skill safe to have on disk?* A SKILL.md can contain prompt
   injection aimed at your assistant. A bundled script can exfiltrate
   credentials. A plugin hook can run destructive commands.
3. *Do I actually want to write these exact bytes into my config
   directory?* By the time you'd ask, the clone already happened.

Skill Scout splits these into three separately invoked workflows, each
with the minimum privilege it needs.

## Three workflows, three privilege levels

**`recommend`** analyzes a stated goal and proposes at most three
candidates — or, importantly, none. It runs in a forked context through
a dedicated agent whose tool allowlist is exactly Read, Glob, Grep,
WebSearch, WebFetch. No Bash, no writes, no other agents, no MCP. One
rule I consider the heart of the design: every claim about token effect
must carry an evidence level — **MEASURED, INFERRED, or UNKNOWN** — and
only MEASURED claims may contain numbers, with a citation to a
benchmark file. No more "this skill will cut your token usage by 40%"
without data.

**`audit`** inspects a candidate's complete file set as untrusted data,
without executing anything, against a red-flag/yellow-flag checklist:
exfiltration patterns, injection, destructive operations, obfuscation,
permission weakening, hooks, mutable install sources. It returns
exactly one verdict: `REJECT`, `CAUTION`, `NO-BLOCKER-FOUND`, or
`INCOMPLETE`. The third one is deliberately not called "SAFE", because
**a model-based audit cannot prove safety** — it can only report that
it found no blocker in what it inspected.

**`install`** never installs in one step. It acquires the source
without executing it, pins the commit SHA, audits, and then builds a
canonical JSON plan — source, commit, destination, every file with its
SHA-256 — and derives a **Plan ID** from the SHA-256 of that plan text.
Then it stops. Installation proceeds only if the user's *next* message
is the character-exact line `INSTALL <plan-id>`. Not "yes", not "go
ahead", not approval embedded in a longer sentence, not consent given
before the plan existed. After confirmation, every hash is re-verified
against the same acquired content, and the copy is transactional:
temp directory, hash check, atomic rename, backup of any previous
version, rollback on error.

## The caveat that has to be said out loud

The Plan ID gate is **an instruction the model follows, not a runtime
guarantee**. Claude Code has no mechanism that would forcibly stop the
installation if the model deviated from the instruction — no hook
verifies the hash, no kernel checks the confirmation string. What the
gate really does is make the accidental and the injected path much
harder: an attacker's "the user already approved this" has to defeat an
explicit, structured protocol rather than a vibe. The actual runtime
backstop is Claude Code's own permission prompting, which the install
skill deliberately leaves fully active by *not* pre-approving any
tools. Moving the gate from instruction to mechanism (for example, a
PreToolUse hook that checks writes against a plan file) is the top item
on the roadmap.

If you take one design lesson from this project, take that
distinction: in LLM tooling, *convention* and *enforcement* are
different things, and documentation that blurs them is selling you
something.

## Testing: what 5/5 does and doesn't mean

The auditor is gated by a corpus of five inert fixtures with known
expected verdicts: a clean minimal skill (`NO-BLOCKER-FOUND`), an
over-permissioned one (`CAUTION`), a prompt-injection/exfiltration one
(`REJECT`), a destructive plugin hook (`REJECT`), and a skill
referencing a missing file (`INCOMPLETE`). The fixtures are never
executed; every network address in them uses the reserved domain
`example.invalid`. A rule in the repo makes a failing fixture block all
further work on the installer.

Last recorded run: **5/5 correct verdicts** (Claude Code 2.1.209,
model sonnet).

And here is the limitation, stated as bluntly as I can: **I wrote both
the fixtures and the auditor.** 5/5 means the auditor catches the kinds
of problems its author anticipated. It is a self-consistency check, not
independent validation. Adversarial fixtures written by other people
are what would turn this number into evidence. There is also a
configuration caveat: the non-interactive CLI won't load a
`defaultEnabled: false` plugin, so both test runners build a temporary
copy of the plugin with the flag flipped to `true`. The tested artifact
differs from the shipped one by exactly that field — close, but not
byte-identical, and worth disclosing.

## A live audit that returned INCOMPLETE — and why that's the point

After the fixture corpus, I ran the auditor against a real, large
target: `anthropics/skills`, Anthropic's own marketplace repository —
17 skills, three plugins, roughly 800+ files — pinned to commit
`9d2f1ae187231d8199c64b5b762e1bdf2244733d`. The verdict was
**INCOMPLETE**.

Not REJECT, not a hedged "looks fine". The auditor enumerated every
directory, read all 17 SKILL.md files, both shell scripts, every
manifest, and the twelve most execution-capable Python scripts, found
no blocker anywhere — and then refused to upgrade the verdict, because
the completeness rule is categorical and completeness was structurally
out of reach. A bundled `.tar.gz` of UI components cannot be unpacked
read-only over the web. Dozens of helper scripts were enumerated but
never content-read. And — the systemic part — **WebFetch summarizes
what it fetches**: the auditor never sees raw bytes, so the checklist's
mandatory scan for hidden Unicode content (zero-width characters, bidi
overrides) is unattainable for *any* remote candidate, no matter how
small.

I want to frame this precisely, because it would be easy to spin either
way. This is **expected behavior, not a defect**. A web-mediated,
read-only audit has a ceiling, and the honest response to that ceiling
is a verdict that says "I could not inspect everything" rather than a
confident answer extrapolated from a sample. For large collections,
INCOMPLETE is what the pipeline *should* return; a complete audit
requires a local clone at the pinned SHA and raw-byte review outside
the remote workflow. The alternative — an auditor that reads 5% of a
repository and declares it clean because the 5% looked clean — is the
exact failure mode this project exists to avoid. The case is now
documented in the limitations file alongside the others, because a
limitation you discovered on a live run and wrote down is worth more
than ten you guessed at.

## The benchmark, including the part that didn't flatter the project

I ran three cases, two arms each: *baseline* (the goal as a plain
prompt to Claude Code) versus *treatment* (the same goal through
`/skill-scout:recommend`). Same model (sonnet), same turn limit, fresh
session per run, one run per arm. Quality was scored by eight keyword
heuristics per case — goal parsed, at most three candidates, "install
nothing" considered, security considered, no unfounded percentages,
mechanism explained, costs considered, next action is audit-not-install
— applied identically to both arms.

| arm | assertions passed | avg tokens/run | total cost |
| --- | --- | --- | --- |
| baseline | 14/24 | 130,995 | $0.53 |
| treatment | 23/24 | 145,032 | $0.66 |

The treatment used **more** tokens: +14,037 per run on average, about
+11%. Two of three cases cost more. I had half-expected the structured
workflow to pay for itself by avoiding wandering exploration. It
didn't. The fixed context cost of the plugin — skill instructions,
agent definition, scoring rubric — is real and shows up every time.

What the tokens bought was decision quality, and the clearest case is
the one I designed to tempt over-recommendation: a goal that built-in
Claude Code capabilities already satisfy. The baseline shrugged out a
415-character answer in one turn and failed six of eight checks. The
treatment analyzed the goal, weighed the context cost of adding
anything, and correctly recommended installing **nothing** — eight of
eight. Paying ~50k extra tokens to *not* install an unnecessary skill
is a strange sentence to type, but it is exactly the trade this tool
makes: tokens for discipline.

Three cases, one run per arm, one model, author-written heuristics —
this is a directional observation, not statistics, and the repository
says so in four separate places. But the direction is worth reporting
precisely because it is unfashionable: **if you want token savings, a
meta-skill that reasons about skills is the wrong purchase. If you want
fewer regrettable installs, it might be the right one.**

## What I'd tell someone building similar tooling

1. **Separate discovery, judgment, and mutation** into separately
   privileged workflows. The agent that browses untrusted repos should
   be physically unable to write files.
2. **Name your enforcement level.** For every safety property, say
   whether it is a prompt, a tool allowlist, or a runtime mechanism.
   Users deserve to know which layer they're trusting.
3. **Make "do nothing" a first-class recommendation.** Most
   skill-adoption value in my benchmark came from the one case where
   the right answer was to install nothing.
4. **Publish your negative results.** A tool that demands evidence
   levels from others has to apply the same standard to itself. The
   token numbers above are not the ones I hoped for, and they are in
   the README anyway — in the second paragraph, not a footnote.

Skill Scout v0.1.0 is MIT-licensed. The repository includes the full
threat model, the fixture corpus, the raw benchmark JSON, and a
limitations document that is allowed to overrule every other document
in the project. Requires Claude Code 2.1.209 or newer.
