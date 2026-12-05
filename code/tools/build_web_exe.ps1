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

$requiredFiles = @(
    $source,
    (Join-Path $webRoot 'index.html'),
    (Join-Path $webRoot 'styles.css'),
    (Join-Path $webRoot 'ui.mjs'),
    (Join-Path $webRoot 'game.mjs'),
    (Join-Path $dataRoot 'goods.json'),
    (Join-Path $dataRoot 'customers.json')
)

foreach ($item in $requiredFiles) {
    if (-not (Test-Path $item)) { throw "missing file: $item" }
}

$resolvedOut = [System.IO.Path]::GetFullPath($OutputDir)
New-Item -ItemType Directory -Force -Path $resolvedOut | Out-Null
$exe = Join-Path $resolvedOut 'TobeGodShop.exe'

Write-Host "compiling -> $exe"

& $csc /nologo /target:winexe /optimize+ /codepage:65001 "/out:$exe" `
    /reference:System.dll `
    /reference:System.Core.dll `
    /reference:System.Drawing.dll `
    /reference:System.Windows.Forms.dll `
    "/resource:$webRoot\index.html,index.html" `
    "/resource:$webRoot\styles.css,styles.css" `
    "/resource:$webRoot\ui.mjs,ui.mjs" `
    "/resource:$webRoot\game.mjs,game.mjs" `
    "/resource:$dataRoot\goods.json,goods.json" `
    "/resource:$dataRoot\customers.json,customers.json" `
    $source

if ($LASTEXITCODE -ne 0) {
    throw "csc failed with exit code $LASTEXITCODE"
}

$info = Get-Item $exe
Write-Host ("done: {0} ({1:N0} KB)" -f $info.FullName, ($info.Length / 1KB))