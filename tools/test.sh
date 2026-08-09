#!/usr/bin/env sh
set -eu

SCRIPT_DIR=$(CDPATH= cd -P "$(dirname "$0")" && pwd)
REPO_ROOT=$(CDPATH= cd -P "$SCRIPT_DIR/.." && pwd)
SERVER_DIR="$REPO_ROOT/server"
CLIENT_DIR="$REPO_ROOT/client"
SERVER_CONFIGURED=0
CLIENT_CONFIGURED=0
FAILED=0

[ -f "$SERVER_DIR/pyproject.toml" ] && SERVER_CONFIGURED=1
[ -f "$CLIENT_DIR/package.json" ] && CLIENT_CONFIGURED=1

if [ "$SERVER_CONFIGURED" -eq 0 ] && [ "$CLIENT_CONFIGURED" -eq 0 ]; then
    printf '%s\n' '前后端都尚未初始化，没有可运行的测试。' >&2
    exit 2
fi

if [ "$SERVER_CONFIGURED" -eq 1 ]; then
    if [ ! -x "$SERVER_DIR/.venv/bin/python" ]; then
        printf '%s\n' '后端依赖不存在，请先运行 tools/bootstrap.sh。' >&2
        exit 2
    fi
    if ! (cd "$SERVER_DIR" && "$SERVER_DIR/.venv/bin/python" -m pytest); then
        FAILED=1
    fi
fi

if [ "$CLIENT_CONFIGURED" -eq 1 ]; then
    if [ ! -d "$CLIENT_DIR/node_modules" ]; then
        printf '%s\n' '前端依赖不存在，请先运行 tools/bootstrap.sh。' >&2
        exit 2
    fi
    if ! command -v npm >/dev/null 2>&1; then
        printf '%s\n' '未找到 npm。' >&2
        exit 2
    fi
    if ! (cd "$CLIENT_DIR" && npm run test:unit -- --run); then
        FAILED=1
    fi
fi

if [ "$FAILED" -ne 0 ]; then
    exit 1
fi
printf '%s\n' '全部测试通过。'
