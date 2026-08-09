#!/usr/bin/env sh
set -eu

SCRIPT_DIR=$(CDPATH= cd -P "$(dirname "$0")" && pwd)
REPO_ROOT=$(CDPATH= cd -P "$SCRIPT_DIR/.." && pwd)

if [ -x "$REPO_ROOT/server/.venv/bin/python" ]; then
    PYTHON="$REPO_ROOT/server/.venv/bin/python"
elif command -v python3 >/dev/null 2>&1; then
    PYTHON=python3
elif command -v python >/dev/null 2>&1; then
    PYTHON=python
else
    printf '%s\n' '未找到 Python，无法运行开发进程监管器。请先运行 tools/bootstrap.sh。' >&2
    exit 2
fi

exec "$PYTHON" "$SCRIPT_DIR/_dev.py"
