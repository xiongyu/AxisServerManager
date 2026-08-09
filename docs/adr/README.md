# 架构决策记录（ADR）

本目录保存影响多个模块、涉及安全边界或难以回滚的技术决策。

## 规则

- 状态使用“提议 / 接受 / 废弃 / 被取代”。
- 已接受 ADR 保留历史，不通过改写旧结论掩盖变化。
- 新决策取代旧决策时，双方互相链接。
- ADR 记录“为什么”和后果；实现细节仍放在对应方案或代码文档。

## 当前决策

| ADR | 状态 | 决策 |
| --- | --- | --- |
| [0001](0001-local-first-loopback.md) | 接受 | 本地优先、单用户、默认回环监听 |
| [0002](0002-backend-owns-connections.md) | 接受 | Python 后端拥有全部远程链路与会话 |
| [0003](0003-sqlite-and-migrations.md) | 接受 | SQLite + Alembic 作为初始持久化方案 |
| [0004](0004-rest-and-websocket.md) | 接受 | REST 处理控制面，WebSocket 处理实时会话 |
| [0005](0005-credential-vault.md) | 接受 | 系统密钥存储 + envelope encryption 保护凭据 |
| [0006](0006-ssh-host-key-verification.md) | 接受 | SSH 主机密钥严格校验并显式批准 |
| [0007](0007-protocol-adapter-boundary.md) | 接受 | 协议只共享生命周期，终端与显示数据面分开 |
| [0008](0008-workspace-split-tree.md) | 接受 | 工作区使用版本化 split-tree 布局 |
| [0009](0009-no-session-recording.md) | 接受 | 默认不记录终端内容或远程画面 |
