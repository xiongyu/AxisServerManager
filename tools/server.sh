#!/usr/bin/env sh
set -eu

SCRIPT_DIR=$(CDPATH= cd -P "$(dirname "$0")" && pwd)
REPO_ROOT=$(CDPATH= cd -P "$SCRIPT_DIR/.." && pwd)
SERVER_DIR="$REPO_ROOT/server"
PYTHON="$SERVER_DIR/.venv/bin/python"

if [ ! -f "$SERVER_DIR/pyproject.toml" ]; then
    printf '%s\n' '后端尚未初始化：缺少 server/pyproject.toml。' >&2
    exit 2
fi
if [ ! -x "$PYTHON" ]; then
    printf '%s\n' '后端虚拟环境不存在，请先运行 tools/bootstrap.sh。' >&2
    exit 2
fi

BIND_ADDRESS=${AXIS_SERVER_HOST:-127.0.0.1}
PORT=${AXIS_SERVER_PORT:-8765}
case "$PORT" in
    ''|*[!0-9]*)
        printf '%s\n' "AXIS_SERVER_PORT 必须是 1 到 65535 的整数，当前值：$PORT" >&2
        exit 2
        ;;
esac
if [ "$PORT" -lt 1 ] || [ "$PORT" -gt 65535 ]; then
    printf '%s\n' "AXIS_SERVER_PORT 必须是 1 到 65535 的整数，当前值：$PORT" >&2
    exit 2
fi

cd "$SERVER_DIR"
exec "$PYTHON" -m uvicorn axis_server_manager.main:app --reload --host "$BIND_ADDRESS" --port "$PORT" "$@"
