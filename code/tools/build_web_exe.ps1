# Build the single-file web player: embed the Godot Web export into the exe.
#   powershell -ExecutionPolicy Bypass -File code\tools\build_web_exe.ps1
# Output: build\TobeGodShop.exe
# Requires: .NET Framework 4.x csc.exe (ships with Windows) + a prior Godot Web export
#           (run code\tools\build_godot_web.ps1 first; output goes to build\web\).
# NOTE: keep this file ASCII-only. Windows PowerShell 5.1 reads BOM-less scripts as ANSI.

param(
    [string]$OutputDir = (Join-Path $PSScriptRoot '..\..\build'),
    [string]$WebBuildDir = (Join-Path $PSScriptRoot '..\..\build\web')
)

$ErrorActionPreference = 'Stop'

$csc = 'C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe'
if (-not (Test-Path $csc)) {
    throw "csc.exe not found: $csc (requires .NET Framework 4.x)"
}

$codeRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$source = Join-Path $codeRoot 'web\host\Program.cs'
$assemblyInfo = Join-Path $codeRoot 'web\host\AssemblyInfo.cs'

if (-not (Test-Path $source)) { throw "missing source: $source" }
if (-not (Test-Path $assemblyInfo)) { throw "missing assembly info: $assemblyInfo" }
if (-not (Test-Path $WebBuildDir)) { throw "missing Godot Web export: $WebBuildDir (run build_godot_web.ps1 first)" }

# Embed all Godot Web export files (flat: index.html / index.js / index.wasm / index.pck,
# plus optional brotli copies index.*.br).
$assets = @()
foreach ($asset in Get-ChildItem -Path $WebBuildDir -File) {
    $assets += [pscustomobject]@{ FullName = $asset.FullName; Name = $asset.Name }
}

if ($assets.Count -eq 0) { throw "no assets found under $WebBuildDir" }

$names = @{}
foreach ($asset in $assets) {
    if ($names.ContainsKey($asset.Name)) {
        throw "duplicate asset name: $($asset.Name)"
    }
    $names[$asset.Name] = $true
}

foreach ($required in @('index.html', 'index.js', 'index.wasm', 'index.pck')) {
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
$cscArgs += $assemblyInfo

& $csc @cscArgs

if ($LASTEXITCODE -ne 0) {
    throw "csc failed with exit code $LASTEXITCODE"
}

$info = Get-Item $exe
Write-Host ("done: {0} ({1:N0} KB)" -f $info.FullName, ($info.Length / 1KB))