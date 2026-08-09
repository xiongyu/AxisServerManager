# client

本目录用于 Vue 3 + TypeScript 前端。前端只负责资产与凭据元数据界面、工作区布局、终端/画面渲染以及用户输入，不直接连接受管服务器，也不持久化秘密。

当前仅初始化目录说明，前端工程尚未创建。接口契约见 [`docs/api-contract.md`](../docs/api-contract.md)。

## 计划内容

```text
client/
├── package.json
├── src/
│   ├── api/                       # REST、WebSocket、DTO
│   ├── stores/                    # 领域状态
│   ├── modules/
│   │   ├── inventory/             # 分组与资产
│   │   ├── credentials/           # 凭据元数据和 vault 状态
│   │   ├── workspace/             # split-tree 平铺
│   │   └── terminal/              # xterm.js 与终端协议
│   └── components/                # 可复用视图组件
└── tests/
```

## 前端边界

- 只连接本地 Python 后端的 REST/WebSocket。
- credential secret 只存在于提交表单的短生命周期内，后端响应不回显，store 不缓存。
- WebSocket ticket 只保存在内存，不写 URL、localStorage 或日志。
- 每个终端窗格独立管理 session/socket/xterm 生命周期。
- 布局 JSON 不保存活动 session ID、终端内容或秘密。

## 计划命令

```powershell
.\tools\bootstrap.ps1
.\tools\client.ps1
```

默认开发地址为 `127.0.0.1:5173`。Vite 开发代理应把 `/api` 与 `/ws` 转发到 `127.0.0.1:8765`，并保持明确 Origin 配置。

## 禁止放置

- SSH/RDP/VNC 客户端协议实现或直接目标主机连接。
- 明文密码、私钥、主密钥、长期令牌或真实资产样例。
- 绕过统一 API client 的硬编码后端地址。
