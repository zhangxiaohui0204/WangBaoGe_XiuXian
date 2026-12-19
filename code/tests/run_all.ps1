# One-command regression for the WangBaoGe project.
#
#   powershell -ExecutionPolicy Bypass -File code\tests\run_all.ps1
#   powershell -ExecutionPolicy Bypass -File code\tests\run_all.ps1 -WithGodot
#   powershell -ExecutionPolicy Bypass -File code\tests\run_all.ps1 -SkipBuild
#
# Steps: node --check -> smoke -> sim 100d -> sim 160d -> web exe -> (godot).
# Prints a metric table that matches docs/ROADMAP.md section 2.
# NOTE: keep this file ASCII-only. Windows PowerShell 5.1 reads BOM-less
#       scripts as ANSI, so non-ASCII text would be corrupted.

param(
    [switch]$WithGodot,
    [switch]$SkipBuild
)

$ErrorActionPreference = 'Stop'

$testsRoot = $PSScriptRoot
$codeRoot = (Resolve-Path (Join-Path $testsRoot '..')).Path
$root = (Resolve-Path (Join-Path $codeRoot '..')).Path
$webRoot = Join-Path $codeRoot 'web'
$smoke = Join-Path $testsRoot 'smoke_web.mjs'
$sim = Join-Path $testsRoot 'sim_full.mjs'

$script:failed = @()

function Invoke-Step {
    param([string]$Name, [scriptblock]$Body)
    Write-Host ""
    Write-Host "== $Name =="
    $global:LASTEXITCODE = 0
    try {
        & $Body
    }
    catch {
        if (-not $script:failed.Contains($Name)) { $script:failed += $Name }
        throw
    }
    if ($null -ne $LASTEXITCODE -and $LASTEXITCODE -ne 0) {
        $script:failed += $Name
        throw "$Name failed (exit $LASTEXITCODE)"
    }
}

function Invoke-NodeCheck {
    $files = @()
    $files += Get-ChildItem -LiteralPath $webRoot -Filter '*.mjs' -File
    $files += Get-ChildItem -LiteralPath $testsRoot -Filter '*.mjs' -File
    foreach ($file in $files) {
        & node --check $file.FullName
        if ($LASTEXITCODE -ne 0) { throw "node --check failed: $($file.Name)" }
    }
    Write-Host "checked $($files.Count) .mjs files"
}

function Get-LastInt {
    param([string]$Text, [string]$Pattern)
    $m = [regex]::Matches($Text, $Pattern)
    if ($m.Count -eq 0) { return $null }
    return [int]$m[$m.Count - 1].Groups[1].Value
}

function Invoke-Sim {
    param([int]$Days)
    $previous = $env:DAYS
    $previousAssert = $env:ASSERT_THRESHOLDS
    $env:DAYS = "$Days"
    $env:ASSERT_THRESHOLDS = "1"
    try {
        $raw = & node $sim 2>&1
        if ($LASTEXITCODE -ne 0) { throw "sim $($Days)d failed (exit $LASTEXITCODE)" }
    }
    finally {
        if ($null -eq $previous) { Remove-Item Env:\DAYS -ErrorAction SilentlyContinue } else { $env:DAYS = $previous }
        if ($null -eq $previousAssert) { Remove-Item Env:\ASSERT_THRESHOLDS -ErrorAction SilentlyContinue } else { $env:ASSERT_THRESHOLDS = $previousAssert }
    }
    $text = ($raw | Out-String)
    $keys = @('STORY_TIMELINE', 'MARKET_MARKS', 'CURVE_MARKS', 'FACTION_SUMMARY', 'THRESHOLD')
    foreach ($line in ($raw | Where-Object { $_ -is [string] })) {
        foreach ($key in $keys) {
            if ($line.StartsWith($key)) { Write-Host $line }
        }
    }
    $result = [pscustomobject]@{
        Days    = $Days
        Story   = Get-LastInt $text '"step":(\d+)'
        Realm15 = Get-LastInt $text '"realm15":(\d+)'
        Money   = Get-LastInt $text '"money":(\d+)'
        Achv    = Get-LastInt $text '"achievements":(\d+)'
    }
    if ($null -eq $result.Story -or $null -eq $result.Money) {
        throw "sim $($Days)d output is missing STORY_TIMELINE / FACTION_SUMMARY"
    }
    return $result
}

function Find-Godot {
    $found = @()
    $cmd = Get-Command godot -ErrorAction SilentlyContinue
    if ($cmd) { $found += $cmd.Source }
    $portableDir = Join-Path $root 'build\tools\godot'
    if (Test-Path -LiteralPath $portableDir) {
        $found += Get-ChildItem -LiteralPath $portableDir -Filter 'Godot*console.exe' -File |
            ForEach-Object { $_.FullName }
    }
    if ($found.Count -eq 0) { return $null }
    return $found[0]
}

function Invoke-GodotScene {
    param([string]$Godot, [string]$Scene, [string]$SuccessPattern)
    $raw = & $Godot --headless --path $codeRoot $Scene 2>&1
    $text = ($raw | Out-String)
    foreach ($line in ($raw | Where-Object { $_ -is [string] })) {
        if ($line.Contains($SuccessPattern) -or $line.StartsWith('STORY_TIMELINE ')) { Write-Host $line }
    }
    if ($LASTEXITCODE -ne 0) { throw "godot $Scene exited $LASTEXITCODE" }
    if (-not $text.Contains($SuccessPattern)) { throw "godot $Scene did not report '$SuccessPattern'" }
}

function Invoke-Parity {
    param([string]$Godot)
    $gen = Join-Path $testsRoot 'parity_gen.mjs'
    $fixtures = Join-Path $testsRoot 'fixtures'
    & node $gen
    if ($LASTEXITCODE -ne 0) { throw "parity_gen failed (exit $LASTEXITCODE)" }
    $files = Get-ChildItem -LiteralPath $fixtures -Filter 'parity_*.json' -File
    if ($files.Count -lt 4) { throw "expected at least 4 parity fixtures, found $($files.Count)" }
    foreach ($file in $files) {
        $env:PARITY_FIXTURE = $file.FullName
        $raw = & $Godot --headless --path $codeRoot 'res://tests/godot/parity_check.tscn' 2>&1
        $text = ($raw | Out-String)
        if ($LASTEXITCODE -ne 0) { throw "parity $($file.Name) exited $LASTEXITCODE" }
        if (-not $text.Contains('PARITY PASS')) {
            $detail = ($raw | Where-Object { $_ -is [string] -and $_.Contains('PARITY FAIL') }) -join ' | '
            throw "parity $($file.Name) failed: $detail"
        }
        Write-Host "PARITY PASS $($file.Name)"
    }
    Remove-Item Env:\PARITY_FIXTURE -ErrorAction SilentlyContinue
}

Write-Host "repo : $root"
Write-Host "node : $(node --version)"

$result100 = $null
$result160 = $null

Invoke-Step 'node --check' { Invoke-NodeCheck }
Invoke-Step 'smoke_web.mjs' { & node $smoke }
Invoke-Step 'sim 100 days' { $script:result100 = Invoke-Sim -Days 100 }
Invoke-Step 'sim 160 days' { $script:result160 = Invoke-Sim -Days 160 }

if (-not $SkipBuild) {
    Invoke-Step 'godot web export' {
        & powershell -ExecutionPolicy Bypass -File (Join-Path $codeRoot 'tools\build_godot_web.ps1')
    }
    Invoke-Step 'web exe build' {
        & powershell -ExecutionPolicy Bypass -File (Join-Path $codeRoot 'tools\build_web_exe.ps1') -OutputDir (Join-Path $root 'build')
    }
}

if ($WithGodot) {
    $godot = Find-Godot
    if (-not $godot) {
        Write-Host ""
        Write-Host "== godot =="
        Write-Host "FAILED: no Godot 4.4 binary found (PATH or build\tools\godot\)."
        Write-Host "Install Godot 4.4 + export templates, see README 'Godot headless' section."
        $script:failed += 'godot'
    }
    else {
        Write-Host ""
        Write-Host "== godot: $godot =="
        Invoke-Step 'godot test_scene' { Invoke-GodotScene -Godot $godot -Scene 'res://tests/godot/test_scene.tscn' -SuccessPattern 'GODOT TESTS PASS' }
        Invoke-Step 'godot sim_100' { Invoke-GodotScene -Godot $godot -Scene 'res://tests/godot/sim_100.tscn' -SuccessPattern 'STORY_TIMELINE ' }
        Invoke-Step 'parity fixtures' { Invoke-Parity -Godot $godot }
    }
}

Write-Host ""
Write-Host "== metrics (compare with docs/ROADMAP.md section 2) =="
if ($result100) {
    $r15 = if ($result100.Realm15 -gt 0) { $result100.Realm15 } else { '-' }
    Write-Host ("100d: story {0}/18  realm15 day {1}  money {2}  achievements {3}" -f $result100.Story, $r15, $result100.Money, $result100.Achv)
}
if ($result160) {
    $r15 = if ($result160.Realm15 -gt 0) { $result160.Realm15 } else { '-' }
    Write-Host ("160d: story {0}/18  realm15 day {1}  money {2}  achievements {3}" -f $result160.Story, $r15, $result160.Money, $result160.Achv)
}

if ($script:failed.Count -gt 0) {
    Write-Host ""
    Write-Host "FAILED: $($script:failed -join ', ')"
    exit 1
}
Write-Host ""
Write-Host 'ALL CHECKS PASSED'
exit 0
