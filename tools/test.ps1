[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$ServerDir = Join-Path $RepoRoot 'server'
$ClientDir = Join-Path $RepoRoot 'client'
$ServerConfigured = Test-Path -LiteralPath (Join-Path $ServerDir 'pyproject.toml')
$ClientConfigured = Test-Path -LiteralPath (Join-Path $ClientDir 'package.json')

if (-not $ServerConfigured -and -not $ClientConfigured) {
    [Console]::Error.WriteLine('前后端都尚未初始化，没有可运行的测试。')
    exit 2
}

$Failed = $false
if ($ServerConfigured) {
    $Python = Join-Path $ServerDir '.venv\Scripts\python.exe'
    if (-not (Test-Path -LiteralPath $Python)) {
        [Console]::Error.WriteLine('后端依赖不存在，请先运行 tools/bootstrap.ps1。')
        exit 2
    }
    Push-Location $ServerDir
    try {
        & $Python -m pytest
        if ($LASTEXITCODE -ne 0) { $Failed = $true }
    }
    finally {
        Pop-Location
    }
}

if ($ClientConfigured) {
    if (-not (Test-Path -LiteralPath (Join-Path $ClientDir 'node_modules'))) {
        [Console]::Error.WriteLine('前端依赖不存在，请先运行 tools/bootstrap.ps1。')
        exit 2
    }
    $Npm = Get-Command 'npm.cmd' -ErrorAction SilentlyContinue
    if ($null -eq $Npm) { $Npm = Get-Command 'npm' -ErrorAction SilentlyContinue }
    if ($null -eq $Npm) {
        [Console]::Error.WriteLine('未找到 npm。')
        exit 2
    }
    Push-Location $ClientDir
    try {
        & $Npm.Source run test:unit -- --run
        if ($LASTEXITCODE -ne 0) { $Failed = $true }
    }
    finally {
        Pop-Location
    }
}

if ($Failed) { exit 1 }
Write-Host '全部测试通过。'
