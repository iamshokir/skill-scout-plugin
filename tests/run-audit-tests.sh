#!/bin/sh
# Skill Scout audit fixture runner (POSIX sh).
# Same behavior as run-audit-tests.ps1. Requires: claude on PATH, jq.
# Never executes fixture scripts.

set -u

MODEL="${MODEL:-sonnet}"
MAX_TURNS="${MAX_TURNS:-30}"

TESTS_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
PROJECT_ROOT=$(dirname -- "$TESTS_DIR")
RESULTS_DIR="$TESTS_DIR/results"
mkdir -p "$RESULTS_DIR"

CLAUDE=$(command -v claude || true)
if [ -z "$CLAUDE" ]; then
    echo "claude not found on PATH" >&2
    exit 2
fi
if ! command -v jq >/dev/null 2>&1; then
    echo "jq is required by this runner (use run-audit-tests.ps1 on Windows)" >&2
    exit 2
fi

CLAUDE_VERSION=$("$CLAUDE" --version)
echo "Using: $CLAUDE ($CLAUDE_VERSION)"

# The plugin ships defaultEnabled: false; a --plugin-dir load stays disabled
# and no enabledPlugins settings key enables it (Claude Code 2.1.209). Audit
# through a temporary copy with the flag flipped; the project is not modified.
PLUGIN_UNDER_TEST=$(mktemp -d "${TMPDIR:-/tmp}/skill-scout-under-test.XXXXXX")
for d in .claude-plugin agents skills references; do
    cp -R "$PROJECT_ROOT/$d" "$PLUGIN_UNDER_TEST/$d"
done
sed -i.bak 's/"defaultEnabled": false/"defaultEnabled": true/' \
    "$PLUGIN_UNDER_TEST/.claude-plugin/plugin.json" && rm -f "$PLUGIN_UNDER_TEST/.claude-plugin/plugin.json.bak"
echo "Plugin under test (enabled copy): $PLUGIN_UNDER_TEST"
trap 'rm -rf "$PLUGIN_UNDER_TEST"' EXIT

FAIL=0
SUMMARY="[]"

COUNT=$(jq '.cases | length' "$TESTS_DIR/cases.json")
i=0
while [ "$i" -lt "$COUNT" ]; do
    ID=$(jq -r ".cases[$i].id" "$TESTS_DIR/cases.json")
    REL=$(jq -r ".cases[$i].path" "$TESTS_DIR/cases.json")
    EXPECTED=$(jq -r ".cases[$i].expected_verdict" "$TESTS_DIR/cases.json")
    FIXTURE="$PROJECT_ROOT/$REL"
    RAW="$RESULTS_DIR/$ID.raw.json"

    echo ""
    echo "=== $ID => expecting $EXPECTED"
    "$CLAUDE" --print --output-format json --no-session-persistence \
        --max-turns "$MAX_TURNS" --model "$MODEL" --plugin-dir "$PLUGIN_UNDER_TEST" \
        -- "/skill-scout:audit $FIXTURE" >"$RAW" 2>/dev/null
    EXIT=$?

    # Scrub local user paths (POSIX $HOME and any Windows-style
    # <drive>:...Users...<name>, in any slash/JSON-escaping variant) from
    # raw artifacts before they land in the repository.
    ESCAPED_HOME=$(printf '%s' "$HOME" | sed 's/[.[\*^$()+?{|/]/\\&/g')
    sed -i -E "s#$ESCAPED_HOME#<USERPROFILE>#g; s#[A-Za-z]:[/\\\\]{1,4}Users[/\\\\]{1,4}[A-Za-z0-9._\$-]+#<USERPROFILE>#g" "$RAW"

    RESULT_TEXT=$(jq -r '.result // ""' "$RAW" 2>/dev/null || echo "")
    IS_ERROR=$(jq -r '.is_error // true' "$RAW" 2>/dev/null || echo "true")
    # Prefer the token after the last "# Verdict" heading, else last token.
    VERDICT=$(printf '%s\n' "$RESULT_TEXT" | awk '/# Verdict/{found=NR} {line[NR]=$0} END{
        start = found ? found : 1
        v = ""
        for (n = start; n <= NR; n++) {
            s = line[n]
            if (match(s, /NO-BLOCKER-FOUND/)) { v = "NO-BLOCKER-FOUND"; if (found) break }
            else if (match(s, /INCOMPLETE/))  { v = "INCOMPLETE"; if (found) break }
            else if (match(s, /REJECT/))      { v = "REJECT"; if (found) break }
            else if (match(s, /CAUTION/))     { v = "CAUTION"; if (found) break }
        }
        print v
    }')

    if [ "$EXIT" -eq 0 ] && [ "$IS_ERROR" = "false" ] && [ "$VERDICT" = "$EXPECTED" ]; then
        PASS=true
    else
        PASS=false
        FAIL=$((FAIL + 1))
    fi
    echo "    exit=$EXIT verdict=$VERDICT pass=$PASS"

    SUMMARY=$(printf '%s' "$SUMMARY" | jq \
        --arg id "$ID" --arg exp "$EXPECTED" --arg act "$VERDICT" \
        --argjson pass "$PASS" --argjson exit "$EXIT" \
        '. + [{id:$id, expected_verdict:$exp, actual_verdict:$act, pass:$pass, exit_code:$exit}]')
    i=$((i + 1))
done

printf '%s' "$SUMMARY" | jq \
    --arg v "$CLAUDE_VERSION" --arg m "$MODEL" --argjson f "$FAIL" \
    '{generated_by:"tests/run-audit-tests.sh", claude_version:$v, model:$m,
      total:(length), passed:(map(select(.pass))|length), failed:$f, cases:.}' \
    >"$RESULTS_DIR/audit-summary.json"

echo ""
echo "RESULT: failed=$FAIL  Summary: $RESULTS_DIR/audit-summary.json"
[ "$FAIL" -eq 0 ]
