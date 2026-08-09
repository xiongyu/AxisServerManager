# server

本目录用于 Python 后端：数据持久化、凭据保护、API/WebSocket、SSH/RDP/VNC 链路和会话生命周期。

当前仅初始化目录说明，业务代码尚未创建。后端实现必须遵守根目录 [`AGENTS.md`](../AGENTS.md) 和 [`docs/architecture.md`](../docs/architecture.md) 的边界。

## 计划内容

```text
server/
├── pyproject.toml                 # 包、依赖、工具配置
├── migrations/                    # Alembic 数据库迁移
├── src/axis_server_manager/
│   ├── main.py                    # 应用入口
│   ├── bootstrap.py               # 依赖组装与生命周期
│   ├── api/                       # REST / WebSocket 适配层
│   ├── core/                      # 配置、日志、错误、时间、ID
│   ├── domain/                    # 实体、规则、端口接口
│   ├── application/               # 用例和事务边界
│   ├── infrastructure/            # DB、vault、协议适配器
│   └── runtime/                   # 会话监管、事件、短时 ticket
└── tests/                         # unit / integration / contract
```

## 依赖方向

`api` 和 `infrastructure` 可以依赖 `application/domain`；`domain` 不依赖 FastAPI、SQLAlchemy 或 AsyncSSH。运行中的连接只由 `runtime` 与协议适配器维护。

## 计划命令

初始化后端依赖：

```powershell
.\tools\bootstrap.ps1
```

启动开发后端：

```powershell
.\tools\server.ps1
```

默认入口将是 `axis_server_manager.main:app`，监听 `127.0.0.1:8765`。加入 `pyproject.toml` 后必须同步更新 tools 脚本和开发文档。

## 禁止放置

- 数据库、日志、真实 `.env`、私钥、密码或测试用真实资产清单。
- Vue 组件或浏览器状态管理代码。
- 为绕过架构边界而放在入口文件中的数据库/SSH 业务逻辑。
