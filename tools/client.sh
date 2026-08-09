#!/usr/bin/env sh
set -eu

SCRIPT_DIR=$(CDPATH= cd -P "$(dirname "$0")" && pwd)
REPO_ROOT=$(CDPATH= cd -P "$SCRIPT_DIR/.." && pwd)
CLIENT_DIR="$REPO_ROOT/client"

if [ ! -f "$CLIENT_DIR/package.json" ]; then
    printf '%s\n' '前端尚未初始化：缺少 client/package.json。' >&2
    exit 2
fi
if [ ! -d "$CLIENT_DIR/node_modules" ]; then
    printf '%s\n' '前端依赖不存在，请先运行 tools/bootstrap.sh。' >&2
    exit 2
fi
if ! command -v npm >/dev/null 2>&1; then
    printf '%s\n' '未找到 npm。请先安装项目支持的 Node.js 版本。' >&2
    exit 2
fi

BIND_ADDRESS=${AXIS_CLIENT_HOST:-127.0.0.1}
PORT=${AXIS_CLIENT_PORT:-5173}
case "$PORT" in
    ''|*[!0-9]*)
        printf '%s\n' "AXIS_CLIENT_PORT 必须是 1 到 65535 的整数，当前值：$PORT" >&2
        exit 2
        ;;
esac
if [ "$PORT" -lt 1 ] || [ "$PORT" -gt 65535 ]; then
    printf '%s\n' "AXIS_CLIENT_PORT 必须是 1 到 65535 的整数，当前值：$PORT" >&2
    exit 2
fi

cd "$CLIENT_DIR"
exec npm run dev -- --host "$BIND_ADDRESS" --port "$PORT" "$@"
