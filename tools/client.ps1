[CmdletBinding()]
param(
    [Parameter(ValueFromRemainingArguments = $true)]
    [string[]]$ExtraArguments
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$ClientDir = Join-Path $RepoRoot 'client'
if (-not (Test-Path -LiteralPath (Join-Path $ClientDir 'package.json'))) {
    [Console]::Error.WriteLine('前端尚未初始化：缺少 client/package.json。')
    exit 2
}
if (-not (Test-Path -LiteralPath (Join-Path $ClientDir 'node_modules'))) {
    [Console]::Error.WriteLine('前端依赖不存在，请先运行 tools/bootstrap.ps1。')
    exit 2
}

$Npm = Get-Command 'npm.cmd' -ErrorAction SilentlyContinue
if ($null -eq $Npm) {
    $Npm = Get-Command 'npm' -ErrorAction SilentlyContinue
}
if ($null -eq $Npm) {
    [Console]::Error.WriteLine('未找到 npm。请先安装项目支持的 Node.js 版本。')
    exit 2
}

$BindAddress = if ($env:AXIS_CLIENT_HOST) { $env:AXIS_CLIENT_HOST } else { '127.0.0.1' }
$PortText = if ($env:AXIS_CLIENT_PORT) { $env:AXIS_CLIENT_PORT } else { '5173' }
$Port = 0
if (-not [int]::TryParse($PortText, [ref]$Port) -or $Port -lt 1 -or $Port -gt 65535) {
    [Console]::Error.WriteLine("AXIS_CLIENT_PORT 必须是 1 到 65535 的整数，当前值：$PortText")
    exit 2
}

Push-Location $ClientDir
try {
    & $Npm.Source run dev -- --host $BindAddress --port $Port @ExtraArguments
    $ExitCode = $LASTEXITCODE
}
finally {
    Pop-Location
}
exit $ExitCode
