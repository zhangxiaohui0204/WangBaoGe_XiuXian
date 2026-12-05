# Build the single-file web player: embed web pages and data tables into the exe.
#   powershell -ExecutionPolicy Bypass -File code\tools\build_web_exe.ps1
# Output: build\TobeGodShop.exe
# Requires: .NET Framework 4.x csc.exe (ships with Windows).
# NOTE: keep this file ASCII-only. Windows PowerShell 5.1 reads BOM-less scripts as ANSI.

param(
    [string]$OutputDir = (Join-Path $PSScriptRoot '..\..\build')
)

$ErrorActionPreference = 'Stop'

$csc = 'C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe'
if (-not (Test-Path $csc)) {
    throw "csc.exe not found: $csc (requires .NET Framework 4.x)"
}

$codeRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$webRoot = Join-Path $codeRoot 'web'
$dataRoot = Join-Path $codeRoot 'data'
$source = Join-Path $webRoot 'host\Program.cs'

if (-not (Test-Path $source)) { throw "missing source: $source" }

# Auto-collect assets so adding a new .mjs or .json never needs script edits.
$webAssets = Get-ChildItem -Path $webRoot -File | Where-Object {
    $_.Extension -in @('.html', '.css', '.mjs')
}
$dataAssets = Get-ChildItem -Path $dataRoot -File -Filter '*.json'

$assets = @($webAssets) + @($dataAssets)
if ($assets.Count -eq 0) { throw "no assets found under $webRoot or $dataRoot" }

$names = @{}
foreach ($asset in $assets) {
    if ($names.ContainsKey($asset.Name)) {
        throw "duplicate asset name: $($asset.Name)"
    }
    $names[$asset.Name] = $true
}

foreach ($required in @('index.html', 'ui.mjs', 'game.mjs', 'art.mjs', 'goods.json', 'customers.json', 'shop_levels.json')) {
    if (-not $names.ContainsKey($required)) { throw "missing required asset: $required" }
}

$resolvedOut = [System.IO.Path]::GetFullPath($OutputDir)
New-Item -ItemType Directory -Force -Path $resolvedOut | Out-Null
$exe = Join-Path $resolvedOut 'TobeGodShop.exe'

Write-Host "compiling -> $exe  (assets: $($assets.Count))"

$cscArgs = @(
    '/nologo',
    '/target:winexe',
    '/optimize+',
    '/codepage:65001',
    "/out:$exe",
    '/reference:System.dll',
    '/reference:System.Core.dll',
    '/reference:System.Drawing.dll',
    '/reference:System.Windows.Forms.dll'
)

foreach ($asset in $assets) {
    $cscArgs += "/resource:$($asset.FullName),$($asset.Name)"
}
$cscArgs += $source

& $csc @cscArgs

if ($LASTEXITCODE -ne 0) {
    throw "csc failed with exit code $LASTEXITCODE"
}

$info = Get-Item $exe
Write-Host ("done: {0} ({1:N0} KB)" -f $info.FullName, ($info.Length / 1KB))