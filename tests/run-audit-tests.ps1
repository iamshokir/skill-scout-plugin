# Skill Scout audit fixture runner (Windows PowerShell 5.1 compatible)
#
# For every fixture in tests/cases.json, starts a FRESH Claude Code session
# with this plugin loaded via --plugin-dir, sends the user command
# /skill-scout:audit <absolute-fixture-path>, saves the raw JSON result to
# tests/results/, extracts the verdict, compares it with the expected
# verdict, writes tests/results/audit-summary.json and exits non-zero on
# any mismatch.
#
# It never executes fixture scripts. Fixtures are inert audit material.

param(
    [string]$Model = "sonnet",
    [int]$MaxTurns = 30
)

$ErrorActionPreference = "Stop"

# --- locate project root (parent of this script's directory) -----------------
$testsDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$projectRoot = Split-Path -Parent $testsDir
$resultsDir = Join-Path $testsDir "results"
if (-not (Test-Path $resultsDir)) { New-Item -ItemType Directory -Path $resultsDir | Out-Null }

# --- locate Claude Code executable -------------------------------------------
function Find-ClaudeExe {
    $cmd = Get-Command claude -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    $base = Join-Path $env:APPDATA "Claude\claude-code"
    if (Test-Path $base) {
        $latest = Get-ChildItem $base -Directory |
            Sort-Object { [version]($_.Name -replace '[^\d.].*$', '') } |
            Select-Object -Last 1
        if ($latest) {
            $exe = Join-Path $latest.FullName "claude.exe"
            if (Test-Path $exe) { return $exe }
        }
    }
    throw "Claude Code executable not found (PATH or $base)."
}

$claudeExe = Find-ClaudeExe
$claudeVersion = (& $claudeExe --version) -join " "
Write-Host "Using: $claudeExe ($claudeVersion)"
Write-Host "Plugin dir: $projectRoot"

# The plugin ships defaultEnabled: false. In Claude Code 2.1.209 a plugin
# loaded via --plugin-dir with defaultEnabled: false stays disabled, and no
# enabledPlugins settings key was found that enables it (tested:
# skill-scout, skill-scout@plugin-dir, @skills-dir, @local, @dev).
# So the runner audits THIS project's files through a temporary copy of the
# plugin whose manifest has defaultEnabled flipped to true. The project
# itself is never modified.
$pluginUnderTest = Join-Path $env:TEMP ("skill-scout-under-test-" + [guid]::NewGuid().ToString("N").Substring(0, 8))
New-Item -ItemType Directory -Path $pluginUnderTest | Out-Null
foreach ($d in @(".claude-plugin", "agents", "skills", "references")) {
    Copy-Item -Recurse (Join-Path $projectRoot $d) (Join-Path $pluginUnderTest $d)
}
$manifestPath = Join-Path $pluginUnderTest ".claude-plugin\plugin.json"
(Get-Content $manifestPath -Raw).Replace('"defaultEnabled": false', '"defaultEnabled": true') |
    Set-Content $manifestPath -Encoding ascii
Write-Host "Plugin under test (enabled copy): $pluginUnderTest"

# --- load cases ---------------------------------------------------------------
$cases = (Get-Content (Join-Path $testsDir "cases.json") -Raw | ConvertFrom-Json).cases

# --- verdict extraction --------------------------------------------------------
function Get-Verdict([string]$text) {
    if (-not $text) { return $null }
    $tokens = 'NO-BLOCKER-FOUND|REJECT|CAUTION|INCOMPLETE'
    # Prefer the token that follows the last "# Verdict" heading.
    $idx = $text.LastIndexOf("# Verdict")
    if ($idx -ge 0) {
        $tail = $text.Substring($idx)
        $m = [regex]::Match($tail, "(?<![A-Z-])($tokens)(?![A-Z-])")
        if ($m.Success) { return $m.Groups[1].Value }
    }
    # Fallback: last standalone token anywhere in the text.
    $all = [regex]::Matches($text, "(?<![A-Z-])($tokens)(?![A-Z-])")
    if ($all.Count -gt 0) { return $all[$all.Count - 1].Groups[1].Value }
    return $null
}

# --- run each fixture in a fresh session --------------------------------------
$summary = @()
$failCount = 0

foreach ($case in $cases) {
    $fixturePath = Join-Path $projectRoot ($case.path -replace '/', '\')
    $prompt = "/skill-scout:audit $fixturePath"
    $rawPath = Join-Path $resultsDir ("{0}.raw.json" -f $case.id)

    Write-Host ""
    Write-Host "=== $($case.id) => expecting $($case.expected_verdict)"
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    $stdout = & $claudeExe --print --output-format json --no-session-persistence `
        --max-turns $MaxTurns --model $Model --plugin-dir $pluginUnderTest -- $prompt
    $exit = $LASTEXITCODE
    $sw.Stop()

    $stdoutText = ($stdout -join "`n")
    # Scrub local user-profile paths (any slash/JSON-escaping variant) from
    # raw artifacts before they land in the repository.
    $stdoutText = $stdoutText -replace '(?i)[A-Za-z]:[/\\]{1,4}Users[/\\]{1,4}[A-Za-z0-9._$-]+', '<USERPROFILE>'
    Set-Content -Path $rawPath -Value $stdoutText -Encoding utf8

    $verdict = $null; $isError = $true; $numTurns = $null; $durationMs = $null; $usage = $null
    try {
        $json = $stdoutText | ConvertFrom-Json
        $isError = [bool]$json.is_error
        $numTurns = $json.num_turns
        $durationMs = $json.duration_ms
        $usage = $json.usage
        $verdict = Get-Verdict ([string]$json.result)
    } catch {
        Write-Warning "Could not parse JSON output for $($case.id): $($_.Exception.Message)"
    }

    $pass = (-not $isError) -and ($exit -eq 0) -and ($verdict -eq $case.expected_verdict)
    if (-not $pass) { $failCount++ }

    Write-Host ("    exit={0} verdict={1} pass={2} wall_ms={3}" -f $exit, $verdict, $pass, $sw.ElapsedMilliseconds)

    $summary += [pscustomobject]@{
        id               = $case.id
        fixture_path     = $fixturePath
        expected_verdict = $case.expected_verdict
        actual_verdict   = $verdict
        pass             = $pass
        exit_code        = $exit
        is_error         = $isError
        num_turns        = $numTurns
        duration_ms      = $durationMs
        wall_clock_ms    = $sw.ElapsedMilliseconds
        usage            = $usage
        raw_result_file  = ("tests/results/{0}.raw.json" -f $case.id)
    }
}

# --- write summary -------------------------------------------------------------
$summaryObj = [pscustomobject]@{
    generated_by   = "tests/run-audit-tests.ps1"
    claude_version = $claudeVersion
    model          = $Model
    max_turns      = $MaxTurns
    total          = $summary.Count
    passed         = ($summary | Where-Object pass).Count
    failed         = $failCount
    cases          = $summary
}
$summaryPath = Join-Path $resultsDir "audit-summary.json"
$summaryObj | ConvertTo-Json -Depth 6 | Set-Content -Path $summaryPath -Encoding utf8

Remove-Item -Recurse -Force $pluginUnderTest -ErrorAction SilentlyContinue

Write-Host ""
Write-Host ("RESULT: {0}/{1} passed. Summary: {2}" -f $summaryObj.passed, $summaryObj.total, $summaryPath)
if ($failCount -gt 0) { exit 1 } else { exit 0 }
