#!/usr/bin/env sh
set -eu

SCRIPT_DIR=$(CDPATH= cd -P "$(dirname "$0")" && pwd)
REPO_ROOT=$(CDPATH= cd -P "$SCRIPT_DIR/.." && pwd)
SERVER_DIR="$REPO_ROOT/server"
CLIENT_DIR="$REPO_ROOT/client"
SERVER_CONFIGURED=0
CLIENT_CONFIGURED=0

if [ -f "$REPO_ROOT/.env.example" ] && [ ! -e "$REPO_ROOT/.env" ]; then
    cp "$REPO_ROOT/.env.example" "$REPO_ROOT/.env"
    printf '%s\n' '已从 .env.example 创建本地 .env（未覆盖任何已有文件）。'
fi

if [ -f "$SERVER_DIR/pyproject.toml" ]; then
    SERVER_CONFIGURED=1
    if [ ! -x "$SERVER_DIR/.venv/bin/python" ]; then
        if command -v python3 >/dev/null 2>&1; then
            PYTHON=python3
        elif command -v python >/dev/null 2>&1; then
            PYTHON=python
        else
            printf '%s\n' '未找到 Python。请先安装项目支持的 Python 版本。' >&2
            exit 1
        fi
        "$PYTHON" -m venv "$SERVER_DIR/.venv"
    fi

    VENV_PYTHON="$SERVER_DIR/.venv/bin/python"
    "$VENV_PYTHON" -m pip install --upgrade pip
    "$VENV_PYTHON" -m pip install --editable "${SERVER_DIR}[dev]"
    printf '%s\n' '后端依赖已就绪。'
else
    printf '%s\n' '后端尚未初始化：未找到 server/pyproject.toml，已跳过。'
fi

if [ -f "$CLIENT_DIR/package.json" ]; then
    CLIENT_CONFIGURED=1
    if ! command -v npm >/dev/null 2>&1; then
        printf '%s\n' '未找到 npm。请先安装项目支持的 Node.js 版本。' >&2
        exit 1
    fi
    if [ -f "$CLIENT_DIR/package-lock.json" ]; then
        (cd "$CLIENT_DIR" && npm ci)
    else
        printf '%s\n' '警告：未找到 package-lock.json，将执行 npm install；请提交生成的锁文件。' >&2
        (cd "$CLIENT_DIR" && npm install)
    fi
    printf '%s\n' '前端依赖已就绪。'
else
    printf '%s\n' '前端尚未初始化：未找到 client/package.json，已跳过。'
fi

if [ "$SERVER_CONFIGURED" -eq 0 ] && [ "$CLIENT_CONFIGURED" -eq 0 ]; then
    printf '%s\n' '当前是文档与工程骨架阶段；创建前后端清单后重新运行本脚本。'
fi
