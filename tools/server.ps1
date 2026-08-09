[CmdletBinding()]
param(
    [Parameter(ValueFromRemainingArguments = $true)]
    [string[]]$ExtraArguments
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$ServerDir = Join-Path $RepoRoot 'server'
$ProjectFile = Join-Path $ServerDir 'pyproject.toml'
$Python = Join-Path $ServerDir '.venv\Scripts\python.exe'

if (-not (Test-Path -LiteralPath $ProjectFile)) {
    [Console]::Error.WriteLine('后端尚未初始化：缺少 server/pyproject.toml。')
    exit 2
}
if (-not (Test-Path -LiteralPath $Python)) {
    [Console]::Error.WriteLine('后端虚拟环境不存在，请先运行 tools/bootstrap.ps1。')
    exit 2
}

$BindAddress = if ($env:AXIS_SERVER_HOST) { $env:AXIS_SERVER_HOST } else { '127.0.0.1' }
$PortText = if ($env:AXIS_SERVER_PORT) { $env:AXIS_SERVER_PORT } else { '8765' }
$Port = 0
if (-not [int]::TryParse($PortText, [ref]$Port) -or $Port -lt 1 -or $Port -gt 65535) {
    [Console]::Error.WriteLine("AXIS_SERVER_PORT 必须是 1 到 65535 的整数，当前值：$PortText")
    exit 2
}

Push-Location $ServerDir
try {
    & $Python -m uvicorn 'axis_server_manager.main:app' --reload --host $BindAddress --port $Port @ExtraArguments
    $ExitCode = $LASTEXITCODE
}
finally {
    Pop-Location
}
exit $ExitCode
