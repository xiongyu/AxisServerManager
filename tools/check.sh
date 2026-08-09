#!/usr/bin/env sh
set -eu

SCRIPT_DIR=$(CDPATH= cd -P "$(dirname "$0")" && pwd)
REPO_ROOT=$(CDPATH= cd -P "$SCRIPT_DIR/.." && pwd)
SERVER_DIR="$REPO_ROOT/server"
CLIENT_DIR="$REPO_ROOT/client"

REQUIRED_PATHS='AGENTS.md
README.md
.gitignore
.env.example
docs/README.md
docs/product-scope.md
docs/architecture.md
docs/data-model.md
docs/api-contract.md
docs/security.md
docs/development.md
docs/roadmap.md
docs/adr/README.md
docs/adr/0001-local-first-loopback.md
docs/adr/0002-backend-owns-connections.md
docs/adr/0003-sqlite-and-migrations.md
docs/adr/0004-rest-and-websocket.md
docs/adr/0005-credential-vault.md
docs/adr/0006-ssh-host-key-verification.md
docs/adr/0007-protocol-adapter-boundary.md
docs/adr/0008-workspace-split-tree.md
docs/adr/0009-no-session-recording.md
server/README.md
client/README.md
tools/README.md
tools/_dev.py
tools/bootstrap.ps1
tools/bootstrap.sh
tools/server.ps1
tools/server.sh
tools/client.ps1
tools/client.sh
tools/dev.ps1
tools/dev.sh
tools/test.ps1
tools/test.sh
tools/check.ps1
tools/check.sh'

MISSING=''
OLD_IFS=$IFS
IFS='
'
for RELATIVE_PATH in $REQUIRED_PATHS; do
    if [ ! -e "$REPO_ROOT/$RELATIVE_PATH" ]; then
        if [ -n "$MISSING" ]; then
            MISSING="$MISSING、"
        fi
        MISSING="$MISSING$RELATIVE_PATH"
    fi
done
IFS=$OLD_IFS

if [ -n "$MISSING" ]; then
    printf '%s\n' "缺少必需的仓库文件：$MISSING" >&2
    exit 1
fi
printf '%s\n' '仓库结构检查通过。'

if [ -f "$SERVER_DIR/pyproject.toml" ]; then
    PYTHON="$SERVER_DIR/.venv/bin/python"
    if [ ! -x "$PYTHON" ]; then
        printf '%s\n' '后端依赖不存在，请先运行 tools/bootstrap.sh。' >&2
        exit 2
    fi
    (cd "$SERVER_DIR" && "$PYTHON" -m ruff format --check .)
    (cd "$SERVER_DIR" && "$PYTHON" -m ruff check .)
    (cd "$SERVER_DIR" && "$PYTHON" -m mypy src)
    (cd "$SERVER_DIR" && "$PYTHON" -m pytest)
else
    printf '%s\n' '后端尚未初始化，跳过后端质量门禁。'
fi

if [ -f "$CLIENT_DIR/package.json" ]; then
    if [ ! -d "$CLIENT_DIR/node_modules" ]; then
        printf '%s\n' '前端依赖不存在，请先运行 tools/bootstrap.sh。' >&2
        exit 2
    fi
    if ! command -v npm >/dev/null 2>&1; then
        printf '%s\n' '未找到 npm。' >&2
        exit 2
    fi
    (cd "$CLIENT_DIR" && npm run format:check)
    (cd "$CLIENT_DIR" && npm run lint)
    (cd "$CLIENT_DIR" && npm run type-check)
    (cd "$CLIENT_DIR" && npm run test:unit -- --run)
    (cd "$CLIENT_DIR" && npm run build)
else
    printf '%s\n' '前端尚未初始化，跳过前端质量门禁。'
fi

printf '%s\n' '全部可用检查通过。'
