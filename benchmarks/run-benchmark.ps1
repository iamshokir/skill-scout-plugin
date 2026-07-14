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
    [int]$MaxTurns,
    # Recompute benchmark.json/.md from existing raw files without invoking
    # the CLI again (used after fixing result-parsing bugs; the raw data is
    # never modified).
    [switch]$Reaggregate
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

# --- parse one raw result file --------------------------------------------------
# Token accounting: the top-level `usage` object is EMPTY (all zeros) when a
# skill runs through `context: fork` + `agent:` — the real consumption is
# reported per-model in `modelUsage`. So tokens are summed across all entries
# of `modelUsage` for both arms; the top-level fields are kept as fallback.
function Parse-Raw([string]$caseId, [string]$arm, [string]$rawPath, [int]$exit, $wallMs) {
    $entry = [ordered]@{
        case_id = $caseId; arm = $arm; exit_code = $exit
        wall_clock_ms = $wallMs
        raw_result_file = "benchmarks/results/{0}.{1}.raw.json" -f $caseId, $arm
    }
    try {
        $json = Get-Content $rawPath -Raw | ConvertFrom-Json
        $in = 0; $outT = 0; $cc = 0; $cr = 0; $cost = 0.0
        $models = @()
        if ($json.modelUsage) {
            foreach ($p in $json.modelUsage.PSObject.Properties) {
                $models += $p.Name
                $m = $p.Value
                if ($m.inputTokens) { $in += [long]$m.inputTokens }
                if ($m.outputTokens) { $outT += [long]$m.outputTokens }
                if ($m.cacheCreationInputTokens) { $cc += [long]$m.cacheCreationInputTokens }
                if ($m.cacheReadInputTokens) { $cr += [long]$m.cacheReadInputTokens }
                if ($m.costUSD) { $cost += [double]$m.costUSD }
            }
        }
        if (($in + $outT + $cc + $cr) -eq 0 -and $json.usage) {
            $u = $json.usage
            if ($u.input_tokens) { $in = [long]$u.input_tokens }
            if ($u.output_tokens) { $outT = [long]$u.output_tokens }
            if ($u.cache_creation_input_tokens) { $cc = [long]$u.cache_creation_input_tokens }
            if ($u.cache_read_input_tokens) { $cr = [long]$u.cache_read_input_tokens }
        }
        $asserts = Test-Assertions ([string]$json.result)
        $passed = (@($asserts.Values) | Where-Object { $_ }).Count
        $entry.is_error = [bool]$json.is_error
        $entry.num_turns = $json.num_turns
        $entry.duration_ms = $json.duration_ms
        $entry.input_tokens = $in
        $entry.output_tokens = $outT
        $entry.cache_creation_input_tokens = $cc
        $entry.cache_read_input_tokens = $cr
        $entry.total_tokens = $in + $outT + $cc + $cr
        $entry.cost_usd = [math]::Round($cost, 6)
        $entry.models = $models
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

# --- run one arm ---------------------------------------------------------------
function Invoke-Arm([string]$caseId, [string]$arm, [string]$prompt, [bool]$withPlugin) {
    $rawPath = Join-Path $resultsDir ("{0}.{1}.raw.json" -f $caseId, $arm)
    if ($Reaggregate) {
        Write-Host ("--- {0} / {1} (reaggregate from existing raw)" -f $caseId, $arm)
        return Parse-Raw $caseId $arm $rawPath 0 $null
    }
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
    # Scrub local user-profile paths (any slash/JSON-escaping variant) from
    # raw artifacts before they land in the repository.
    $stdoutText = $stdoutText -replace '(?i)[A-Za-z]:[/\\]{1,4}Users[/\\]{1,4}[A-Za-z0-9._$-]+', '<USERPROFILE>'
    Set-Content -Path $rawPath -Value $stdoutText -Encoding utf8
    return Parse-Raw $caseId $arm $rawPath $exit $sw.ElapsedMilliseconds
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
        cost_usd_sum = [math]::Round(($subset | Measure-Object cost_usd -Sum).Sum, 4)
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
$md += "| case | arm | pass | total tokens | input | output | cache create | cache read | cost USD | turns | duration ms |"
$md += "|---|---|---|---|---|---|---|---|---|---|---|"
foreach ($r in $runs) {
    if ($r.is_error) {
        $md += "| $($r.case_id) | $($r.arm) | ERROR | - | - | - | - | - | - | - | - |"
    } else {
        $md += "| $($r.case_id) | $($r.arm) | $($r.assertions_passed)/$($r.assertions_total) | $($r.total_tokens) | $($r.input_tokens) | $($r.output_tokens) | $($r.cache_creation_input_tokens) | $($r.cache_read_input_tokens) | $($r.cost_usd) | $($r.num_turns) | $($r.duration_ms) |"
    }
}
$md += ""
$md += "Note: token fields are summed across all entries of the CLI's per-model"
$md += "``modelUsage`` (the top-level ``usage`` object is empty for skills that run"
$md += "through ``context: fork`` + ``agent:``). ``num_turns`` is 0 for forked runs"
$md += "because the CLI does not count subagent turns at the top level."
$md += ""
$md += "## Aggregates"
$md += ""
foreach ($s in @($baselineStats, $treatmentStats)) {
    $md += "- **$($s.arm)**: $($s.runs) runs, $($s.errors) errors, assertions $($s.assertions_passed)/$($s.assertions_total), avg total tokens $($s.total_tokens_avg), sum cost USD $($s.cost_usd_sum), avg duration $($s.duration_ms_avg) ms"
}
$md += ""
$md += "## Data-driven conclusion"
$md += ""
if ($baselineStats.runs -gt 0 -and $treatmentStats.runs -gt 0) {
    $tokenDelta = $treatmentStats.total_tokens_avg - $baselineStats.total_tokens_avg
    if ($tokenDelta -gt 0) {
        $md += "- **Token cost**: treatment used MORE tokens on average (+$tokenDelta/run). Token savings are NOT demonstrated by this data."
    } elseif ($tokenDelta -lt 0) {
        $md += "- **Token cost**: treatment used fewer tokens on average ($tokenDelta/run) in this small sample; not statistically significant."
    } else {
        $md += "- **Token cost**: no average difference observed."
    }
    $md += "- **Quality (assertion pass rate)**: baseline $($baselineStats.assertions_passed)/$($baselineStats.assertions_total) vs treatment $($treatmentStats.assertions_passed)/$($treatmentStats.assertions_total)."
    $md += "- With 3 cases and 1 run per arm, the honest overall verdict on token economics is: **insufficient data to claim savings**."
}
$md += ""
$md += "## Caveat"
$md += ""
$md += $report.caveat
$md -join "`n" | Set-Content (Join-Path $resultsDir "benchmark.md") -Encoding utf8

Remove-Item -Recurse -Force $pluginUnderTest -ErrorAction SilentlyContinue

Write-Host ""
Write-Host "Wrote benchmarks/results/benchmark.json and benchmark.md"
