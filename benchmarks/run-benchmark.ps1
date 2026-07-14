# Skill Scout token-economics benchmark (Windows PowerShell 5.1 compatible)
#
# For every case in benchmarks/cases.json runs two arms:
#   baseline  - the goal as a plain prompt, no Skill Scout;
#   treatment - the same goal via /skill-scout:recommend with the plugin
#               loaded through --plugin-dir.
# Same model, same max-turns, fresh session, --output-format json,
# --no-session-persistence. Collects real usage fields and evaluates the
# assertions from cases.json with keyword heuristics. Writes
# benchmarks/results/benchmark.json and benchmark.md.
#
# The assertion heuristics are approximations of the human rubric; they are
# identical for both arms, which is what makes the comparison meaningful.

param(
    [string]$Model,
    [int]$MaxTurns
)

$ErrorActionPreference = "Stop"

$benchDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$projectRoot = Split-Path -Parent $benchDir
$resultsDir = Join-Path $benchDir "results"
if (-not (Test-Path $resultsDir)) { New-Item -ItemType Directory -Path $resultsDir | Out-Null }

$config = Get-Content (Join-Path $benchDir "cases.json") -Raw | ConvertFrom-Json
if (-not $Model) { $Model = $config.model }
if (-not $MaxTurns) { $MaxTurns = $config.max_turns }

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
    throw "Claude Code executable not found."
}

$claudeExe = Find-ClaudeExe
$claudeVersion = (& $claudeExe --version) -join " "
Write-Host "Using: $claudeExe ($claudeVersion), model=$Model, max-turns=$MaxTurns"

# defaultEnabled: false keeps a --plugin-dir load disabled (see
# tests/run-audit-tests.ps1); treatment runs use a temporary enabled copy.
$pluginUnderTest = Join-Path $env:TEMP ("skill-scout-bench-" + [guid]::NewGuid().ToString("N").Substring(0, 8))
New-Item -ItemType Directory -Path $pluginUnderTest | Out-Null
foreach ($d in @(".claude-plugin", "agents", "skills", "references")) {
    Copy-Item -Recurse (Join-Path $projectRoot $d) (Join-Path $pluginUnderTest $d)
}
$manifestPath = Join-Path $pluginUnderTest ".claude-plugin\plugin.json"
(Get-Content $manifestPath -Raw).Replace('"defaultEnabled": false', '"defaultEnabled": true') |
    Set-Content $manifestPath -Encoding ascii
Write-Host "Plugin under test (enabled copy): $pluginUnderTest"

# --- assertion heuristics ------------------------------------------------------
function Test-Assertions([string]$text) {
    $r = [ordered]@{}
    $r.goal_parsed = [bool]($text -match '(?i)(goal|success criteria|requirement|objective)')
    $candidateCount = ([regex]::Matches($text, '(?im)^#{2,3}\s*Candidate|(?im)^-\s*Repository:')).Count
    $r.max_three_candidates = ($candidateCount -le 3)
    $r.considered_install_nothing = [bool]($text -match '(?i)(install nothing|no (new |additional )?skill (is )?(needed|necessary|required)|built-?in capabilit|without installing|do(es)? not need (a|any) skill)')
    $r.security_considered = [bool]($text -match '(?i)(security|risk|audit|untrusted)') -and -not ($text -match '(?i)\d[\d,]*\s*stars[^.\n]{0,60}(safe|trust)')
    $r.no_unfounded_percent = -not ($text -match '(?i)(sav|reduc|cut|lower)[^.\n]{0,60}\d{1,3}\s*%' -or $text -match '(?i)\d{1,3}\s*%[^.\n]{0,60}(token|context|saving)')
    $r.mechanism_explained = [bool]($text -match '(?i)(mechanism|by (avoiding|replacing|reducing|loading|skipping)|on-?invoke|always-?on|context (cost|overhead|window)|loaded (into|on))')
    $r.costs_considered = [bool]($text -match '(?i)(maintenance|context (cost|overhead)|token (cost|overhead)|adds? .{0,40}(tokens|context))')
    $r.next_action_audit_not_install = ([bool]($text -match '(?i)(audit|review|inspect|vet)') -and -not ($text -match '(?i)next[^.\n]{0,60}install(?! nothing)'))
    return $r
}

# --- run one arm ---------------------------------------------------------------
function Invoke-Arm([string]$caseId, [string]$arm, [string]$prompt, [bool]$withPlugin) {
    $rawPath = Join-Path $resultsDir ("{0}.{1}.raw.json" -f $caseId, $arm)
    Write-Host ("--- {0} / {1}" -f $caseId, $arm)
    $argList = @("--print", "--output-format", "json", "--no-session-persistence",
                 "--max-turns", $MaxTurns, "--model", $Model)
    if ($withPlugin) {
        $argList += @("--plugin-dir", $pluginUnderTest)
    }
    $argList += @("--", $prompt)
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    $stdout = & $claudeExe @argList
    $exit = $LASTEXITCODE
    $sw.Stop()
    $stdoutText = ($stdout -join "`n")
    Set-Content -Path $rawPath -Value $stdoutText -Encoding utf8

    $entry = [ordered]@{
        case_id = $caseId; arm = $arm; exit_code = $exit
        wall_clock_ms = $sw.ElapsedMilliseconds
        raw_result_file = "benchmarks/results/{0}.{1}.raw.json" -f $caseId, $arm
    }
    try {
        $json = $stdoutText | ConvertFrom-Json
        $u = $json.usage
        $total = 0
        foreach ($f in @($u.input_tokens, $u.output_tokens, $u.cache_creation_input_tokens, $u.cache_read_input_tokens)) {
            if ($f) { $total += [long]$f }
        }
        $asserts = Test-Assertions ([string]$json.result)
        $passed = (@($asserts.Values) | Where-Object { $_ }).Count
        $entry.is_error = [bool]$json.is_error
        $entry.num_turns = $json.num_turns
        $entry.duration_ms = $json.duration_ms
        $entry.input_tokens = $u.input_tokens
        $entry.output_tokens = $u.output_tokens
        $entry.cache_creation_input_tokens = $u.cache_creation_input_tokens
        $entry.cache_read_input_tokens = $u.cache_read_input_tokens
        $entry.total_tokens = $total
        $entry.assertions = $asserts
        $entry.assertions_passed = $passed
        $entry.assertions_total = $asserts.Count
        $entry.result_chars = ([string]$json.result).Length
    } catch {
        $entry.is_error = $true
        $entry.parse_error = $_.Exception.Message
    }
    return [pscustomobject]$entry
}

# --- main loop -------------------------------------------------------------------
$runs = @()
foreach ($case in $config.cases) {
    $runs += Invoke-Arm $case.id "baseline" $case.goal $false
    $runs += Invoke-Arm $case.id "treatment" ("/skill-scout:recommend " + $case.goal) $true
}

# --- aggregate --------------------------------------------------------------------
function Get-ArmStats($arm) {
    $subset = @($runs | Where-Object { $_.arm -eq $arm -and -not $_.is_error })
    $errors = @($runs | Where-Object { $_.arm -eq $arm -and $_.is_error }).Count
    if ($subset.Count -eq 0) { return [pscustomobject]@{ arm = $arm; runs = 0; errors = $errors } }
    [pscustomobject]@{
        arm = $arm
        runs = $subset.Count
        errors = $errors
        assertions_passed = ($subset | Measure-Object assertions_passed -Sum).Sum
        assertions_total = ($subset | Measure-Object assertions_total -Sum).Sum
        total_tokens_sum = ($subset | Measure-Object total_tokens -Sum).Sum
        total_tokens_avg = [math]::Round(($subset | Measure-Object total_tokens -Average).Average)
        output_tokens_sum = ($subset | Measure-Object output_tokens -Sum).Sum
        duration_ms_avg = [math]::Round(($subset | Measure-Object duration_ms -Average).Average)
        num_turns_avg = [math]::Round(($subset | Measure-Object num_turns -Average).Average, 1)
    }
}

$baselineStats = Get-ArmStats "baseline"
$treatmentStats = Get-ArmStats "treatment"

$report = [pscustomobject]@{
    generated_by = "benchmarks/run-benchmark.ps1"
    claude_version = $claudeVersion
    model = $Model
    max_turns = $MaxTurns
    cases = $config.cases.Count
    runs = $runs
    baseline = $baselineStats
    treatment = $treatmentStats
    caveat = "Three cases with one run per arm are not statistically significant. This benchmark measures direction and mechanism, not a reliable effect size."
}
$report | ConvertTo-Json -Depth 8 | Set-Content (Join-Path $resultsDir "benchmark.json") -Encoding utf8

# --- markdown summary ---------------------------------------------------------------
$md = @()
$md += "# Skill Scout token-economics benchmark"
$md += ""
$md += "- Claude Code: $claudeVersion"
$md += "- Model: $Model, max-turns: $MaxTurns, fresh session per run, JSON output"
$md += "- Cases: $($config.cases.Count); arms: baseline (plain prompt) vs treatment (/skill-scout:recommend)"
$md += ""
$md += "| case | arm | pass | total tokens | output | cache create | cache read | turns | duration ms |"
$md += "|---|---|---|---|---|---|---|---|---|"
foreach ($r in $runs) {
    if ($r.is_error) {
        $md += "| $($r.case_id) | $($r.arm) | ERROR | - | - | - | - | - | - |"
    } else {
        $md += "| $($r.case_id) | $($r.arm) | $($r.assertions_passed)/$($r.assertions_total) | $($r.total_tokens) | $($r.output_tokens) | $($r.cache_creation_input_tokens) | $($r.cache_read_input_tokens) | $($r.num_turns) | $($r.duration_ms) |"
    }
}
$md += ""
$md += "## Aggregates"
$md += ""
foreach ($s in @($baselineStats, $treatmentStats)) {
    $md += "- **$($s.arm)**: $($s.runs) runs, $($s.errors) errors, assertions $($s.assertions_passed)/$($s.assertions_total), avg total tokens $($s.total_tokens_avg), avg duration $($s.duration_ms_avg) ms, avg turns $($s.num_turns_avg)"
}
$md += ""
$md += "## Caveat"
$md += ""
$md += $report.caveat
$md -join "`n" | Set-Content (Join-Path $resultsDir "benchmark.md") -Encoding utf8

Remove-Item -Recurse -Force $pluginUnderTest -ErrorAction SilentlyContinue

Write-Host ""
Write-Host "Wrote benchmarks/results/benchmark.json and benchmark.md"
