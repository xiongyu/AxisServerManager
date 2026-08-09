[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$ServerDir = Join-Path $RepoRoot 'server'
$ClientDir = Join-Path $RepoRoot 'client'
$ServerConfigured = Test-Path -LiteralPath (Join-Path $ServerDir 'pyproject.toml')
$ClientConfigured = Test-Path -LiteralPath (Join-Path $ClientDir 'package.json')

function Assert-LastExitCode {
    param([string]$Action)
    if ($LASTEXITCODE -ne 0) {
        throw "$Action 失败，退出码：$LASTEXITCODE"
    }
}

$EnvExample = Join-Path $RepoRoot '.env.example'
$EnvFile = Join-Path $RepoRoot '.env'
if ((Test-Path -LiteralPath $EnvExample) -and -not (Test-Path -LiteralPath $EnvFile)) {
    Copy-Item -LiteralPath $EnvExample -Destination $EnvFile
    Write-Host '已从 .env.example 创建本地 .env（未覆盖任何已有文件）。'
}

if ($ServerConfigured) {
    $VenvDir = Join-Path $ServerDir '.venv'
    $VenvPython = Join-Path $VenvDir 'Scripts\python.exe'

    if (-not (Test-Path -LiteralPath $VenvPython)) {
        $PyLauncher = Get-Command 'py.exe' -ErrorAction SilentlyContinue
        $Python = Get-Command 'python.exe' -ErrorAction SilentlyContinue
        if ($null -ne $PyLauncher) {
            & $PyLauncher.Source -3 -m venv $VenvDir
        }
        elseif ($null -ne $Python) {
            & $Python.Source -m venv $VenvDir
        }
        else {
            throw '未找到 Python。请先安装项目支持的 Python 版本。'
        }
        Assert-LastExitCode '创建后端虚拟环境'
    }

    & $VenvPython -m pip install --upgrade pip
    Assert-LastExitCode '升级 pip'
    $EditableTarget = "${ServerDir}[dev]"
    & $VenvPython -m pip install --editable $EditableTarget
    Assert-LastExitCode '安装后端开发依赖'
    Write-Host '后端依赖已就绪。'
}
else {
    Write-Host '后端尚未初始化：未找到 server/pyproject.toml，已跳过。'
}

if ($ClientConfigured) {
    $Npm = Get-Command 'npm.cmd' -ErrorAction SilentlyContinue
    if ($null -eq $Npm) {
        $Npm = Get-Command 'npm' -ErrorAction SilentlyContinue
    }
    if ($null -eq $Npm) {
        throw '未找到 npm。请先安装项目支持的 Node.js 版本。'
    }

    Push-Location $ClientDir
    try {
        if (Test-Path -LiteralPath (Join-Path $ClientDir 'package-lock.json')) {
            & $Npm.Source ci
        }
        else {
            Write-Warning '未找到 package-lock.json，将执行 npm install；请提交生成的锁文件。'
            & $Npm.Source install
        }
        Assert-LastExitCode '安装前端依赖'
    }
    finally {
        Pop-Location
    }
    Write-Host '前端依赖已就绪。'
}
else {
    Write-Host '前端尚未初始化：未找到 client/package.json，已跳过。'
}

if (-not $ServerConfigured -and -not $ClientConfigured) {
    Write-Host '当前是文档与工程骨架阶段；创建前后端清单后重新运行本脚本。'
}
