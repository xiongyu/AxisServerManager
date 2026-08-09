[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$Supervisor = Join-Path $PSScriptRoot '_dev.py'
$VenvPython = Join-Path $RepoRoot 'server\.venv\Scripts\python.exe'

if (Test-Path -LiteralPath $VenvPython) {
    & $VenvPython $Supervisor
    exit $LASTEXITCODE
}

$Python = Get-Command 'python.exe' -ErrorAction SilentlyContinue
if ($null -ne $Python) {
    & $Python.Source $Supervisor
    exit $LASTEXITCODE
}

$PyLauncher = Get-Command 'py.exe' -ErrorAction SilentlyContinue
if ($null -ne $PyLauncher) {
    & $PyLauncher.Source -3 $Supervisor
    exit $LASTEXITCODE
}

[Console]::Error.WriteLine('未找到 Python，无法运行开发进程监管器。请先运行 tools/bootstrap.ps1。')
exit 2
