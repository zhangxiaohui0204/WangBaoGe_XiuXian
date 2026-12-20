# Export the Godot project to a Web build (build\web\).
#   powershell -ExecutionPolicy Bypass -File code\tools\build_godot_web.ps1
# Requires: Godot 4.4 (PATH or build\tools\godot\) + export templates 4.4.stable
#           (%APPDATA%\Godot\export_templates\4.4.stable\).
# NOTE: keep this file ASCII-only. Windows PowerShell 5.1 reads BOM-less scripts as ANSI.

param(
    [string]$OutputDir = (Join-Path $PSScriptRoot '..\..\build\web')
)

$ErrorActionPreference = 'Stop'

$codeRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$root = (Resolve-Path (Join-Path $codeRoot '..')).Path

function Find-Godot {
    $cmd = Get-Command godot -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    $portable = Join-Path $root 'build\tools\godot'
    if (Test-Path -LiteralPath $portable) {
        $hit = Get-ChildItem -LiteralPath $portable -Filter 'Godot*console.exe' -File | Select-Object -First 1
        if ($hit) { return $hit.FullName }
    }
    return $null
}

$godot = Find-Godot
if (-not $godot) { throw "Godot 4.4 not found (PATH or build\tools\godot\). See README." }

$templates = Join-Path $env:APPDATA 'Godot\export_templates\4.4.stable'
if (-not (Test-Path -LiteralPath $templates)) {
    throw "export templates missing: $templates (download Godot_v4.4-stable_export_templates.tpz)"
}

$resolvedOut = [System.IO.Path]::GetFullPath($OutputDir)
New-Item -ItemType Directory -Force -Path $resolvedOut | Out-Null
$index = Join-Path $resolvedOut 'index.html'

Write-Host "export web -> $index"
& $godot --headless --path $codeRoot --export-release 'Web' $index
if ($LASTEXITCODE -ne 0) { throw "godot web export failed (exit $LASTEXITCODE)" }
if (-not (Test-Path -LiteralPath $index)) { throw "export did not produce $index" }

# Godot 4.4 no longer compresses on export; generate brotli precompressed copies here
# (host serves .br with Content-Encoding: br when the client accepts it).
& node (Join-Path $codeRoot 'tools\compress_web.mjs') $resolvedOut
if ($LASTEXITCODE -ne 0) { throw "brotli precompression failed (exit $LASTEXITCODE)" }

$total = 0
foreach ($file in Get-ChildItem -LiteralPath $resolvedOut -File) {
    $total += $file.Length
    Write-Host ("  {0,-32} {1,10:N0} KB" -f $file.Name, ($file.Length / 1KB))
}
$raw = (Get-ChildItem -LiteralPath $resolvedOut -File | Where-Object { $_.Extension -ne '.br' } | Measure-Object -Property Length -Sum).Sum
$br = (Get-ChildItem -LiteralPath $resolvedOut -File -Filter '*.br' | Measure-Object -Property Length -Sum).Sum
Write-Host ("done: raw {0:N0} KB / brotli payload {1:N0} KB / on-disk {2:N0} KB" -f ($raw / 1KB), ($br / 1KB), ($total / 1KB))
