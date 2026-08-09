# 总体架构

## 1. 架构结论

Axis Server Manager 采用本地前后端分离、生产同源的架构：Python 后端是资产数据、凭据和所有远程连接的唯一权威；Vue 3 前端是纯展示与输入层。第一阶段使用 SSH，后续 RDP/VNC 只复用通用生命周期，不强行复用 SSH 的字节流模型。

已决定的基线：

- 后端：异步 Python，候选技术栈为 FastAPI、AsyncSSH、SQLAlchemy、Alembic 和 SQLite。
- 前端：Vue 3 + TypeScript + Vite，终端渲染候选为 xterm.js。
- 通信：CRUD/查询使用版本化 REST；实时会话使用 WebSocket。
- 部署：默认本机单用户并监听回环地址；生产构建优先由后端托管前端静态文件以保持同源。
- 数据：业务数据持久化，连接与实时会话由内存中的 Session Supervisor 管理。

具体依赖版本由实现阶段的锁文件固定，不在方案文档中追逐最新版本。

## 2. 系统上下文

```mermaid
flowchart LR
    OP["运维用户"]
    WEB["Vue 3 客户端"]
    CORE["Python 后端"]
    STORE[("SQLite / 凭据密文")]
    KEY["系统密钥存储<br/>或主密码派生密钥"]
    SSH["SSH 服务器<br/>Windows / Linux"]
    RDP["RDP 服务器<br/>V2"]
    VNC["VNC 服务器<br/>V3"]

    OP --> WEB
    WEB <-->|"REST + WebSocket"| CORE
    CORE <--> STORE
    CORE <--> KEY
    CORE <-->|"SSH"| SSH
    CORE -.->|"RDP"| RDP
    CORE -.->|"VNC"| VNC
```

前端与目标服务器之间不存在直接链路。所有认证材料只在后端的受控范围内使用。

## 3. 控制面与数据面

### 控制面

- REST 管理资产组、资产、访问配置、凭据元数据、主机密钥和工作区。
- REST 创建/关闭会话并签发一次性 WebSocket ticket。
- 全局事件通道可在后续用于资产或会话状态变化；首版可用普通查询刷新，不阻塞 SSH 交付。

### 数据面

- 每个终端窗格使用一个 WebSocket，避免首版多路复用增加故障域。
- 浏览器发往后端的二进制帧是终端输入；后端发往浏览器的二进制帧是合并后的 PTY 输出。
- 文本帧承载 `ready`、`resize`、`status`、`exit`、`error` 和心跳控制消息。
- 输出队列有界，并实施背压；禁止因慢客户端无限缓存远程输出。

## 4. 后端组件

```mermaid
flowchart TB
    HTTP["HTTP / WebSocket API"]
    APP["应用用例层"]
    INV["Inventory Service"]
    VAULT["Vault Service"]
    WORK["Workspace Service"]
    SUP["Session Supervisor"]
    TRUST["Host Key Service"]
    PORTS["领域端口"]
    REPO["数据库仓储"]
    ADAPTERS["协议适配器"]

    HTTP --> APP
    APP --> INV
    APP --> VAULT
    APP --> WORK
    APP --> SUP
    SUP --> TRUST
    INV --> PORTS
    VAULT --> PORTS
    WORK --> PORTS
    SUP --> ADAPTERS
    PORTS --> REPO
```

| 组件 | 职责 | 不负责 |
| --- | --- | --- |
| API | 鉴权、校验、DTO、错误映射、协议升级 | 直接写数据库或调用 AsyncSSH |
| Inventory | 分组、资产、访问配置规则 | 解密凭据或持有会话 |
| Vault | 凭据加解密、锁定状态、密钥轮换 | 选择目标服务器 |
| Host Key | 未知/变化指纹挑战与信任记录 | 自动接受主机密钥 |
| Workspace | split-tree 布局校验与持久化 | 保存终端内容 |
| Session Supervisor | 连接/会话状态、并发、清理、背压 | 长期业务数据存储 |
| Protocol Adapter | SSH/RDP/VNC 协议细节 | API DTO 或数据库模型 |
| Repository | 持久化和事务 | 领域决策 |

领域层不得依赖 FastAPI、ORM 或 AsyncSSH，便于协议和数据库替换。

## 5. 前端组件

- `api/`：HTTP、WebSocket 客户端与 DTO。
- `stores/`：bootstrap、inventory、vault、workspace、session 状态。
- `modules/inventory/`：分组树、资产搜索和编辑。
- `modules/credentials/`：凭据元数据表单和 vault 状态；不缓存秘密回显。
- `modules/workspace/`：split-tree、窗格生命周期和布局保存。
- `modules/terminal/`：xterm.js 适配、二进制输入输出、resize 防抖。

布局状态与实时终端对象分离。保存或调整布局不能隐式重建不相关的 SSH 会话。

## 6. 启动与关闭

### 后端启动

1. 读取并校验配置，确定平台数据目录。
2. 获取或初始化设备密钥，确定 vault 状态。
3. 打开 SQLite，启用 foreign keys 和 WAL，执行 Alembic 迁移。
4. 组装仓储、服务、Session Supervisor 和 SSH Adapter。
5. 成功监听本地端口后，`/health/ready` 才返回 ready。
6. 不自动连接资产，不批量解密凭据。

### 前端启动

1. 等待后端 ready。
2. 请求 `/api/v1/bootstrap`。
3. 构建分组树和工作区；vault 锁定时只展示脱敏元数据。
4. 用户打开窗格时才创建 session 和 WebSocket。

### 优雅关闭

1. 停止接受新会话。
2. 向前端广播关闭状态。
3. 关闭终端 channel、底层连接和受控 sidecar。
4. 清理短时 ticket 和内存秘密。
5. 刷新数据库事务并退出。

## 7. 连接与会话

底层连接与交互会话分开建模：一个 SSH transport 后续可以承载多个 channel，但首版可以采用一窗格一连接以降低复杂度。是否引入连接池必须以隔离性、主机端限制和可观测数据为依据，通过新 ADR 决定。

```mermaid
stateDiagram-v2
    [*] --> created
    created --> connecting
    connecting --> awaiting_host_key
    awaiting_host_key --> connecting: 用户批准
    connecting --> active
    active --> closing
    closing --> closed
    connecting --> failed
    awaiting_host_key --> failed
    active --> failed
    closed --> [*]
    failed --> [*]
```

WebSocket 断开默认关闭远端 channel。会话重连、短期输出重放和共享连接均不是首版的隐含承诺。

## 8. 协议扩展边界

三类协议只共享 `connect`、`close`、状态和健康检查生命周期：

```text
ProtocolAdapter
├── connect(profile)
├── close()
├── status()
└── create_session()

TerminalSession（SSH）
├── input(bytes)
├── output(bytes)
└── resize(columns, rows)

DisplaySession（RDP / VNC）
├── frame_events
├── keyboard_mouse_events
└── resize(width, height, dpi)
```

RDP/VNC 可以由 Python 后端监管一个经过验证的原生 sidecar。sidecar 只属于协议基础设施，不得成为新的数据权威或绕开 Vault/Session Supervisor。

## 9. 可观测性

- 每个 HTTP 请求、连接尝试和会话具有不可猜测的 ID，日志可关联但不包含秘密。
- 指标至少覆盖活动连接数、活动会话数、连接时延、失败分类、输出队列水位和清理耗时。
- 审计记录“谁/何时/对哪个实体/执行何种结果”；单用户首版的 actor 可为 `local_user`。
- 默认不采集终端输入、输出、命令历史或录屏。
