# Publishing checklist

Status: **PUBLISHED 2026-08-18** at
<https://github.com/iamshokir/skill-scout-plugin> — public, MIT, default
branch `main`, tag `v0.1.0`, GitHub release "Skill Scout 0.1.0".
Verified by `git ls-remote origin main` returning the same SHA as the
local HEAD (`43cde13`).

Steps 0-3 and 5 below were executed on 2026-08-18. The file is retained
as the reproducible procedure and, more importantly, as the **pre-push
checklist in step 0 that must be re-run before every future push**.

## Step 0 — pre-push verification (re-run before every push)

All four checks passed on 2026-08-18, immediately before the first push:

```powershell
# 1. Official validator, strict mode — must print "Validation passed"
claude plugin validate . --strict

# 2. Secret scan of the working tree AND full git history — must print nothing
git grep -I -nE "sk-ant-|AKIA[0-9A-Z]{16}|ghp_[A-Za-z0-9]{20,}|github_pat_|xox[baprs]-|PRIVATE KEY|AIza[0-9A-Za-z_-]{30,}" $(git rev-list --all)

# 3. No fixture script may carry an executable bit — must print nothing
git ls-files -s tests/fixtures | findstr /R "^100755"

# 4. No local user paths in any commit — must print nothing
git grep -I -lE "[A-Za-z]:[/\\][/\\]?Users[/\\]" $(git rev-list --all)
```

Historical note: raw test artifacts originally contained local Windows
user paths (`…/Users/<name>/…`). Before the first push the entire
git history was rewritten locally (no remote existed, so no force-push
to a published branch was involved) to replace them with the
`<USERPROFILE>` placeholder, and all three test/benchmark runners now
scrub such paths from raw outputs at write time. Check 4 above keeps
this from regressing.

## Step 1 — create the GitHub repository (done 2026-08-18)

Option A, in a browser: https://github.com/new →
name `skill-scout-plugin`, public, **no** auto-generated README/license
(the repo already has both), create.

Option B, with gh — **this is what was actually used**:

```powershell
gh repo create skill-scout-plugin --public --source . --remote origin --push --description "<short description>"
# gh --push does steps 2-3 for you; skip them if you used it.
```

## Step 2 — add the remote (done 2026-08-18)

```powershell
git remote add origin https://github.com/<your-username>/skill-scout-plugin.git
```

## Step 3 — push (no force flags, ever) (done 2026-08-18)

```powershell
git push -u origin main
```

## Step 4 — post-publish verification

```powershell
# marketplace resolves from GitHub
claude
/plugin marketplace add <your-username>/skill-scout-plugin
/plugin install skill-scout@shakir-tools
```

Then confirm in `/plugin` that skill-scout appears **disabled** by
default (`defaultEnabled: false`), and enable it manually.

## Step 5 — tag the release (done 2026-08-18)

```powershell
git tag -a v0.1.0 -m "Skill Scout 0.1.0"
git push origin v0.1.0
```

Optionally create a GitHub release from tag v0.1.0 whose notes are the
`[0.1.0]` section of `CHANGELOG.md`.

## What must NOT be done

- No `git push --force` / `--force-with-lease` to a published branch.
- No editing of published history to remove the path-in-artifact finding
  (decide before the first push).
- Do not claim in any doc that the plugin is published until
  `git ls-remote origin main` succeeds. (It did, on 2026-08-18; that is
  the only basis for the PUBLISHED status at the top of this file.)
