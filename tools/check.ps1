[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$ServerDir = Join-Path $RepoRoot 'server'
$ClientDir = Join-Path $RepoRoot 'client'

$RequiredPaths = @(
    'AGENTS.md',
    'README.md',
    '.gitignore',
    '.env.example',
    'docs/README.md',
    'docs/product-scope.md',
    'docs/architecture.md',
    'docs/data-model.md',
    'docs/api-contract.md',
    'docs/security.md',
    'docs/development.md',
    'docs/roadmap.md',
    'docs/adr/README.md',
    'docs/adr/0001-local-first-loopback.md',
    'docs/adr/0002-backend-owns-connections.md',
    'docs/adr/0003-sqlite-and-migrations.md',
    'docs/adr/0004-rest-and-websocket.md',
    'docs/adr/0005-credential-vault.md',
    'docs/adr/0006-ssh-host-key-verification.md',
    'docs/adr/0007-protocol-adapter-boundary.md',
    'docs/adr/0008-workspace-split-tree.md',
    'docs/adr/0009-no-session-recording.md',
    'server/README.md',
    'client/README.md',
    'tools/README.md',
    'tools/_dev.py',
    'tools/bootstrap.ps1',
    'tools/bootstrap.sh',
    'tools/server.ps1',
    'tools/server.sh',
    'tools/client.ps1',
    'tools/client.sh',
    'tools/dev.ps1',
    'tools/dev.sh',
    'tools/test.ps1',
    'tools/test.sh',
    'tools/check.ps1',
    'tools/check.sh'
)

$Missing = @()
foreach ($RelativePath in $RequiredPaths) {
    if (-not (Test-Path -LiteralPath (Join-Path $RepoRoot $RelativePath))) {
        $Missing += $RelativePath
    }
}
if ($Missing.Count -gt 0) {
    [Console]::Error.WriteLine('缺少必需的仓库文件：' + ($Missing -join '、'))
    exit 1
}
Write-Host '仓库结构检查通过。'

function Invoke-CheckedCommand {
    param(
        [string]$Label,
        [string]$Command,
        [string[]]$CommandArguments,
        [string]$WorkingDirectory
    )

    Write-Host "正在执行：$Label"
    Push-Location $WorkingDirectory
    try {
        & $Command @CommandArguments
        if ($LASTEXITCODE -ne 0) {
            throw "$Label 失败，退出码：$LASTEXITCODE"
        }
    }
    finally {
        Pop-Location
    }
}

if (Test-Path -LiteralPath (Join-Path $ServerDir 'pyproject.toml')) {
    $Python = Join-Path $ServerDir '.venv\Scripts\python.exe'
    if (-not (Test-Path -LiteralPath $Python)) {
        [Console]::Error.WriteLine('后端依赖不存在，请先运行 tools/bootstrap.ps1。')
        exit 2
    }
    Invoke-CheckedCommand '后端格式检查' $Python @('-m', 'ruff', 'format', '--check', '.') $ServerDir
    Invoke-CheckedCommand '后端静态检查' $Python @('-m', 'ruff', 'check', '.') $ServerDir
    Invoke-CheckedCommand '后端类型检查' $Python @('-m', 'mypy', 'src') $ServerDir
    Invoke-CheckedCommand '后端测试' $Python @('-m', 'pytest') $ServerDir
}
else {
    Write-Host '后端尚未初始化，跳过后端质量门禁。'
}

if (Test-Path -LiteralPath (Join-Path $ClientDir 'package.json')) {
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
    Invoke-CheckedCommand '前端格式检查' $Npm.Source @('run', 'format:check') $ClientDir
    Invoke-CheckedCommand '前端静态检查' $Npm.Source @('run', 'lint') $ClientDir
    Invoke-CheckedCommand '前端类型检查' $Npm.Source @('run', 'type-check') $ClientDir
    Invoke-CheckedCommand '前端单元测试' $Npm.Source @('run', 'test:unit', '--', '--run') $ClientDir
    Invoke-CheckedCommand '前端构建' $Npm.Source @('run', 'build') $ClientDir
}
else {
    Write-Host '前端尚未初始化，跳过前端质量门禁。'
}

Write-Host '全部可用检查通过。'
