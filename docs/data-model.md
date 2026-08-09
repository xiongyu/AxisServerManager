# 数据模型

## 1. 建模原则

- 资产表示逻辑服务器，地址和协议属于访问配置；同一资产可以同时拥有 SSH、RDP 和 VNC 入口。
- 凭据与访问配置分离，可安全复用并单独轮换。
- 凭据元数据和密文分表，普通仓储与普通 API 无法意外读取秘密载荷。
- 运行中的连接/会话以内存状态为准；数据库只保留必要的会话结果元数据。
- 所有 ID 使用 UUID，时间使用 UTC，用户可编辑实体带 `revision` 进行乐观并发控制。
- JSON 扩展字段必须按协议或设置 schema 校验，不能成为任意未验证数据的入口。

## 2. 关系概览

```mermaid
erDiagram
    ASSET_GROUP o|--o{ ASSET : contains
    ASSET ||--o{ CONNECTION_PROFILE : exposes
    CREDENTIAL o|--o{ CONNECTION_PROFILE : authenticates
    CREDENTIAL ||--o| CREDENTIAL_SECRET : protects
    CONNECTION_PROFILE ||--o{ SSH_KNOWN_HOST_KEY : trusts
    WORKSPACE o|--o{ SESSION_RECORD : launches
    CONNECTION_PROFILE ||--o{ SESSION_RECORD : uses

    ASSET_GROUP {
      uuid id PK
      uuid parent_id FK
      string name
      int sort_order
      int revision
    }
    ASSET {
      uuid id PK
      uuid group_id FK
      string display_name
      string platform_hint
      bool enabled
      int revision
    }
    CONNECTION_PROFILE {
      uuid id PK
      uuid asset_id FK
      string protocol
      string host
      int port
      string username
      uuid credential_id FK
    }
    CREDENTIAL {
      uuid id PK
      string name
      string kind
      bool has_secret
      int secret_version
    }
    CREDENTIAL_SECRET {
      uuid credential_id PK
      string algorithm
      string key_id
      bytes nonce
      bytes wrapped_dek
      bytes ciphertext
    }
    SSH_KNOWN_HOST_KEY {
      uuid id PK
      uuid connection_profile_id FK
      string key_type
      string fingerprint_sha256
      string trust_state
    }
    WORKSPACE {
      uuid id PK
      string name
      json layout
      int revision
    }
    SESSION_RECORD {
      uuid id PK
      uuid connection_profile_id FK
      string outcome
      datetime started_at
      datetime ended_at
    }
```

图中省略了通用审计字段。每个持久化实体至少包含 `created_at` 和 `updated_at`；软删除实体使用 `archived_at`。

## 3. 核心实体

### 3.1 `asset_groups`

| 字段 | 说明 |
| --- | --- |
| `id` | 主键 |
| `parent_id` | 可空，自引用形成树 |
| `name` | 同一父组内唯一的显示名 |
| `description` | 可空说明 |
| `sort_order` | 同级稳定排序 |
| `revision` | 乐观锁版本 |

约束：不能形成环；删除非空组时必须要求先移动资产和子组，不能级联删除服务器。

### 3.2 `assets`

| 字段 | 说明 |
| --- | --- |
| `id` | 主键 |
| `group_id` | 可空，空值表示“未分组” |
| `display_name` | 用户可识别名称 |
| `platform_hint` | `linux`、`windows`、`unknown`；只用于展示/默认值 |
| `description` | 可空说明 |
| `tags_json` | 经过 schema 校验的标签数组 |
| `enabled` | 是否允许新建会话 |
| `archived_at` | 可空，归档后默认不展示 |
| `revision` | 乐观锁版本 |

第一阶段每个资产属于一个主分组，标签提供交叉分类。若未来确认必须“一台资产出现在多个组”，再通过迁移引入 membership 表，避免首版 UI 产生重复和歧义。

### 3.3 `connection_profiles`

| 字段 | 说明 |
| --- | --- |
| `id` | 主键 |
| `asset_id` | 所属资产 |
| `protocol` | `ssh`、`rdp`、`vnc`；首版只允许 `ssh` |
| `label` | 例如“内网 SSH” |
| `host` / `port` | 目标地址和端口；端口范围 1–65535 |
| `username` | 登录用户名，可空以支持 SSH 配置/Agent 策略 |
| `credential_id` | 可空凭据引用 |
| `options_json` | 由对应协议 schema 校验的非秘密选项 |
| `enabled` | 是否允许连接 |
| `revision` | 乐观锁版本 |

地址位于访问配置而不位于资产，使一个逻辑服务器可拥有内网、公网、跳板入口和后续图形协议入口。`options_json` 不得直接拼成 shell 命令或原生进程参数。

跳板机/ProxyJump 不是 V1 必交付。将来可增加 `jump_profile_id`，并校验循环依赖。

### 3.4 `credentials` 与 `credential_secrets`

`credentials` 只保存可展示元数据：

- `id`、`name`、`kind`（`password`、`ssh_private_key`、`ssh_agent`）。
- `username_hint`、`has_secret`、`secret_version`、`last_used_at`。
- 通用时间和 `revision`。

`credential_secrets` 保存加密载荷：

- `credential_id`、`algorithm`、`key_id`、唯一 `nonce`、`wrapped_dek`、`ciphertext`。
- AAD 绑定 credential ID、kind 和 secret version，防止密文跨记录替换。

普通列表/详情查询只能访问 `credentials`。删除仍被访问配置引用的凭据应返回冲突；不允许静默把相关主机改成无凭据状态。

### 3.5 `ssh_known_host_keys`

- 绑定规范化后的目标 host、port 和访问配置。
- 保存 key type、SHA-256 fingerprint、必要的公钥材料、信任状态、首次发现/批准/最近发现时间。
- 未知密钥先生成临时 challenge，不得在批准前发送用户凭据。
- 指纹变化产生新 challenge 并硬阻断；替换信任记录必须明确展示旧、新指纹并产生审计事件。

### 3.6 `workspaces`

- `name`：工作区名称。
- `layout_json`：版本化 split-tree。
- `auto_restore`：首版固定或默认 `false`，只恢复布局，不自动连接。
- `revision`：并发修改保护。

推荐布局示例：

```json
{
  "schema_version": 1,
  "root": {
    "type": "split",
    "direction": "horizontal",
    "ratio": 0.55,
    "first": {
      "type": "pane",
      "connection_profile_id": "uuid-or-null",
      "title": "web-01"
    },
    "second": {
      "type": "pane",
      "connection_profile_id": "uuid-or-null",
      "title": "db-01"
    }
  }
}
```

布局保存访问配置引用和显示偏好，不保存 WebSocket ticket、会话 ID、终端缓冲或解密凭据。

### 3.7 `session_records`

只保存最小生命周期元数据：

- session ID、访问配置 ID、可空 workspace ID。
- 开始/结束时间、最终 outcome、退出码、脱敏错误码。
- 不保存按键、命令、stdout/stderr、屏幕内容或认证材料。

活动状态由 Session Supervisor 管理。后端重启后，未正常结束的记录可标记为 `interrupted`，但不能声称恢复了远端会话。

### 3.8 `audit_events` 与 `settings`

审计事件记录实体变更、凭据使用结果、主机密钥批准/替换、vault 锁定状态和连接结果。载荷采用白名单 schema，不记录秘密或终端内容。

设置使用命名空间和版本化 JSON schema；未知键默认拒绝或保留但不启用。安全关键配置优先来自受保护的配置源，而不是可被普通前端任意更新的 `settings`。

## 4. 事务与迁移

- SQLite 启用 foreign keys、WAL 和合理 busy timeout。
- 所有 schema 变化通过 Alembic；启动迁移必须互斥且失败即不进入 ready。
- API 更新携带 `revision`；版本不匹配返回 `409 REVISION_CONFLICT`。
- 跨表操作（例如创建凭据元数据和密文）在单事务中完成。
- 归档资产不会级联删除凭据、主机密钥、会话结果或审计事件。
- 备份/恢复必须校验 schema 版本，并在恢复前保留可回滚副本。
