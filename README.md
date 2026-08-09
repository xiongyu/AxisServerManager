# Axis Server Manager

Axis Server Manager 是一个面向日常运维的非侵入式服务器管理工具。它集中管理资产分组、访问配置和凭据，并通过后端统一建立远程连接；前端只负责展示终端、接收输入和编排多窗格工作区。

当前仓库处于**方案与工程骨架初始化阶段**，尚未包含可交付的 SSH 客户端实现。当前文档中的路线图能力不代表已经完成。

## 核心原则

- **非侵入式**：受管服务器不安装专用 Agent；Windows 与 Linux 第一阶段统一使用 SSH。
- **后端持链**：SSH/RDP/VNC 链路、凭据和会话生命周期只存在于 Python 后端。
- **前端纯交互**：Vue 3 前端只展示数据与远程画面、收集输入，不直接接触受管主机。
- **安全默认值**：本地监听、加密凭据、SSH 主机指纹校验、敏感字段脱敏。
- **渐进演进**：先完成 SSH，再扩展 RDP，最后扩展 VNC；共用资产、凭据和工作区模型。

## 分阶段目标

| 阶段 | 范围 | 关键交付 |
| --- | --- | --- |
| V1 | SSH | 分组与资产管理、凭据管理、SSH PTY、终端缩放、多终端平铺、断线清理 |
| V2 | RDP | RDP 访问配置、远程桌面会话、显示与输入通道、剪贴板策略 |
| V3 | VNC | VNC 访问配置、画面与输入通道、质量/带宽策略 |

## 运行时关系

```mermaid
flowchart LR
    UI["Vue 3 前端<br/>展示、输入、平铺"]
    API["Python 后端<br/>数据、凭据、链路、会话"]
    DB[("本地数据库")]
    KEY["系统密钥或主密钥"]
    HOSTS["Windows / Linux 服务器"]

    UI <-->|"REST + WebSocket"| API
    API <--> DB
    API --> KEY
    API <-->|"SSH；后续 RDP / VNC"| HOSTS
```

后端启动时先完成配置校验、数据库迁移和资产元数据加载，准备就绪后再提供 API。前端通过 `/api/v1/bootstrap` 获取分组、资产、工作区和能力信息。后端不会在启动时自动连接全部资产；连接只在用户打开会话或显式测试时按需建立。

## 仓库结构

```text
AxisServerManager/
├── AGENTS.md                 # 协作与工程约束
├── README.md                 # 项目入口
├── docs/                     # 产品和技术方案
├── server/                   # Python 后端（后续实现）
├── client/                   # Vue 3 前端（后续实现）
└── tools/                    # 引导、启动和检查脚本
```

详细文档从 [`docs/README.md`](docs/README.md) 开始阅读。

## 开发命令

Windows：

```powershell
.\tools\bootstrap.ps1
.\tools\dev.ps1
.\tools\check.ps1
```

Linux/macOS：

```bash
./tools/bootstrap.sh
./tools/dev.sh
./tools/check.sh
```

初始化阶段只有结构检查会实际执行。后续加入 `server/pyproject.toml` 与 `client/package.json` 后，引导和启动脚本会自动启用对应项目。脚本的完整行为见 [`tools/README.md`](tools/README.md)。

## 默认开发地址

- 前端：`http://127.0.0.1:5173`
- 后端：`http://127.0.0.1:8765`
- API 前缀：`/api/v1`
- WebSocket 前缀：`/ws/v1`

这些端口是开发默认值，可由环境变量覆盖；生产部署方式将在实现阶段通过 ADR 固化。

## 许可证

仓库当前尚未选择开源许可证。在许可证明确前，请勿假定代码可以公开再分发。
