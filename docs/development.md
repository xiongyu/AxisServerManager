# 开发方案

## 1. 当前状态

仓库当前只包含方案、目录约束和开发脚本。`server/pyproject.toml` 与 `client/package.json` 尚未创建，因此 `bootstrap` 会提示并跳过对应依赖，`server`、`client`、`dev` 和 `test` 会给出可行动错误。结构检查可以立即执行。

实现阶段应先建立最小可运行闭环：后端 health/ready/bootstrap → 前端读取 bootstrap → 自动化测试，再进入资产 CRUD 和 SSH 会话。

## 2. 候选技术栈

### 后端

- Python 异步应用。
- FastAPI / Uvicorn：HTTP 与 WebSocket。
- Pydantic Settings：配置校验。
- SQLAlchemy 2 + Alembic：持久化和迁移。
- SQLite WAL：本地单用户数据。
- AsyncSSH：第一阶段 SSH 连接和 PTY。
- `cryptography` + 系统 keyring：凭据库。
- pytest、Ruff、mypy：测试和质量门禁。

### 前端

- Vue 3 + TypeScript + Vite。
- Pinia：领域状态。
- Vue Router：页面路由。
- xterm.js：SSH 终端渲染。
- Vitest + Vue Test Utils：单元/组件测试。
- Playwright：关键端到端流程（在基础闭环稳定后引入）。

依赖版本和 Python/Node 最低支持范围由实现阶段的 `pyproject.toml`、`package.json` 和锁文件固定。不要在全局环境安装项目依赖。

## 3. 计划目录

```text
server/
├── pyproject.toml
├── migrations/
├── src/axis_server_manager/
│   ├── main.py
│   ├── bootstrap.py
│   ├── api/
│   ├── core/
│   ├── domain/
│   ├── application/
│   ├── infrastructure/
│   └── runtime/
└── tests/
    ├── unit/
    ├── integration/
    └── contract/

client/
├── package.json
├── src/
│   ├── api/
│   ├── stores/
│   ├── modules/
│   │   ├── inventory/
│   │   ├── credentials/
│   │   ├── workspace/
│   │   └── terminal/
│   └── components/
└── tests/
```

实际创建每个目录时增加对应 `README.md`，说明层级职责和依赖方向。

## 4. 开发命令

所有脚本都从自身位置解析仓库根目录，可从任意当前目录运行。

| 目的 | Windows | Linux/macOS |
| --- | --- | --- |
| 初始化依赖 | `tools\bootstrap.ps1` | `./tools/bootstrap.sh` |
| 单独启动后端 | `tools\server.ps1` | `./tools/server.sh` |
| 单独启动前端 | `tools\client.ps1` | `./tools/client.sh` |
| 同时启动 | `tools\dev.ps1` | `./tools/dev.sh` |
| 运行测试 | `tools\test.ps1` | `./tools/test.sh` |
| 提交前门禁 | `tools\check.ps1` | `./tools/check.sh` |

默认后端为 `127.0.0.1:8765`，前端为 `127.0.0.1:5173`。脚本不会自动终止占用端口的其他进程，也不会请求管理员权限。

## 5. 配置

`.env.example` 只包含非秘密应用默认值。`bootstrap` 只会在 `.env` 不存在时复制示例，绝不覆盖现有本地配置。后端实现应把仓库根目录的 `.env` 作为显式配置源。

tools 脚本不会把 `.env` 当作 shell/PowerShell 执行。监听地址、端口和 ready 等待时间从启动脚本的父进程环境读取，避免 dotenv 内容变成命令执行入口。例如 PowerShell 使用 `$env:AXIS_SERVER_PORT = '9000'`，POSIX shell 使用 `AXIS_SERVER_PORT=9000 ./tools/dev.sh`。

初始环境变量：

| 变量 | 默认值 | 说明 |
| --- | --- | --- |
| `AXIS_ENV` | `development` | 配置环境 |
| `AXIS_ALLOWED_ORIGINS` | localhost 开发地址 | 明确 Origin allowlist |
| `AXIS_LOG_LEVEL` | `INFO` | 日志级别 |
| `AXIS_DATA_DIR` | 平台应用数据目录 | 数据库/日志等运行数据根目录 |

启动脚本读取以下父进程环境变量：

| 变量 | 默认值 | 说明 |
| --- | --- | --- |
| `AXIS_SERVER_HOST` | `127.0.0.1` | 后端监听地址 |
| `AXIS_SERVER_PORT` | `8765` | 后端监听端口 |
| `AXIS_CLIENT_HOST` | `127.0.0.1` | Vite 监听地址 |
| `AXIS_CLIENT_PORT` | `5173` | Vite 监听端口 |
| `AXIS_SERVER_HEALTH_URL` | 根据后端地址推导 | `dev` 等待的 ready URL |
| `AXIS_DEV_READY_TIMEOUT` | `30` | 等待后端 ready 的秒数 |

vault 主密码、服务端凭据和 WebSocket ticket 不得通过 `.env` 保存。生产配置需在打包方案确定后增加单独文档。

## 6. 后端开发规则

- 启动函数显式组装依赖；避免隐藏的模块导入副作用。
- API DTO、领域实体和 ORM 模型分别定义。
- 连接库异常映射为稳定的领域错误码。
- 数据库集成测试使用临时目录和独立数据库。
- SSH 集成测试使用受控测试服务，不依赖开发者真实 `~/.ssh` 或服务器。
- 时间、ID、keyring 和协议适配器可注入，便于确定性测试。

## 7. 前端开发规则

- 通过统一 API client 访问后端，开发时由 Vite 代理 `/api`、`/ws`。
- Pinia store 不保存 credential secret 或长期 WebSocket ticket。
- xterm.js 实例由 terminal module 管理，Vue 组件只处理挂载和用户交互。
- resize 使用观察器和防抖，组件卸载必须释放 listener、socket 和终端实例。
- 所有错误态提供重试/确认/打开设置等可行动入口。

## 8. 测试分层

- **单元测试**：领域规则、布局树、错误映射、加密封装、状态机。
- **集成测试**：数据库迁移、仓储、vault/keyring 适配器、SSH 测试服务。
- **契约测试**：OpenAPI DTO、WebSocket 控制帧和错误码。
- **前端组件测试**：分组树、表单、split-tree、终端生命周期。
- **端到端测试**：启动顺序、bootstrap、主机密钥批准、打开/关闭多终端。

测试数据只使用生成的临时密钥和保留地址，不能包含真实基础设施信息。

## 9. 完成定义

一个功能只有同时满足以下条件才视为完成：

- 行为和失败路径有自动化测试。
- `tools/check` 通过。
- API、数据模型和安全影响已更新文档。
- 不新增明文秘密、无限队列或默认外网监听。
- 新目录包含 README，跨模块决策包含 ADR。
- 启动、取消和关闭路径不会遗留连接或进程。
