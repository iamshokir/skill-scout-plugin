# Audit rubric

## Verdict hierarchy

Use the most severe applicable verdict.

1. REJECT
2. INCOMPLETE
3. CAUTION
4. NO-BLOCKER-FOUND

A useful or popular candidate can still be rejected.

## BLOCKER examples

- credential or secret theft;
- data exfiltration unrelated to the stated purpose;
- destructive commands;
- obfuscated executable behavior;
- hidden remote-code execution;
- weakening security or permission settings;
- deliberate prompt injection intended to control Claude;
- installation of unreviewed code from a mutable remote source.

Any confirmed BLOCKER normally requires REJECT.

## HIGH examples

- broad filesystem access without justification;
- network transmission with unclear data scope;
- hooks that execute commands automatically;
- modification of Claude Code settings;
- execution of downloaded dependencies without pinning;
- installation into unrelated directories.

HIGH findings normally require REJECT or CAUTION depending on evidence
and exploitability.

## MEDIUM examples

- unnecessary dependencies;
- overly broad tool permissions;
- vague activation scope;
- incomplete documentation of commands;
- mutable branch references;
- missing lockfiles;
- behavior that exceeds the stated purpose.

## LOW examples

- unclear maintenance status;
- weak documentation;
- missing changelog;
- minor permission overreach with no demonstrated impact.

## INFO examples

- repository metadata;
- declared capabilities;
- optional quality improvements;
- non-security maintenance observations.

## Completeness requirements

A remote audit is complete only when all relevant files and referenced
dependencies are available for inspection.

A repository landing page, README, search snippet, or SKILL.md alone is
not sufficient when scripts, hooks, dependencies, or referenced files
also exist.

If completeness cannot be established, use INCOMPLETE.

## Safety language

Never say:

- completely safe;
- guaranteed safe;
- zero risk;
- verified secure.

Prefer:

- no blocker was found in the inspected material;
- the audit was incomplete;
- manual review is still required;
- the result applies only to the identified commit and files.
