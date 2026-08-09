# API 与实时协议契约

## 1. 通用约定

- REST 前缀：`/api/v1`。
- WebSocket 前缀：`/ws/v1`。
- 健康检查：`/health/live` 与 `/health/ready`，不放在业务版本前缀下。
- JSON 字段统一使用 `snake_case`；时间为 UTC RFC 3339；ID 为 UUID 字符串。
- 修改请求使用实体 `revision` 实现乐观锁。
- 列表接口统一支持 `limit`、`cursor`，稳定返回 `items` 和 `next_cursor`。
- `DELETE` 的物理删除或归档语义必须在资源文档中明确，不能因实现方便改变。

## 2. 错误格式

所有预期错误返回统一结构：

```json
{
  "error": {
    "code": "SSH_HOST_KEY_UNKNOWN",
    "message": "需要确认服务器主机密钥",
    "request_id": "c3b1...",
    "details": {
      "challenge_id": "c58a..."
    }
  }
}
```

- `code` 是稳定机器码；前端分支逻辑不得依赖中文 `message`。
- `message` 面向用户且不泄漏秘密或内部堆栈。
- `details` 使用每个错误码定义的白名单结构。
- 未处理异常对外返回 `INTERNAL_ERROR` 和 request ID，详细堆栈只进入脱敏后的后端日志。

建议初始错误码：`VALIDATION_ERROR`、`NOT_FOUND`、`REVISION_CONFLICT`、`RESOURCE_IN_USE`、`VAULT_LOCKED`、`CREDENTIAL_UNAVAILABLE`、`SSH_HOST_KEY_UNKNOWN`、`SSH_HOST_KEY_CHANGED`、`AUTHENTICATION_FAILED`、`CONNECTION_TIMEOUT`、`SESSION_NOT_ACTIVE`、`BACKPRESSURE_LIMIT`。

## 3. 启动与健康

| 方法 | 路径 | 说明 |
| --- | --- | --- |
| `GET` | `/health/live` | 进程可响应，不代表依赖已就绪 |
| `GET` | `/health/ready` | 配置、vault 状态判定、数据库迁移和服务组装完成 |
| `GET` | `/api/v1/bootstrap` | 返回前端首屏需要的非秘密数据与能力 |

`bootstrap` 建议响应：

```json
{
  "api_version": "v1",
  "capabilities": {
    "protocols": ["ssh"],
    "workspace_schema_version": 1
  },
  "vault": {
    "state": "unlocked"
  },
  "groups": [],
  "assets": [],
  "connection_profiles": [],
  "workspaces": []
}
```

响应不包含 credential secret、WebSocket ticket、活动终端缓冲或后端主密钥信息。数据量增长后可以只返回索引和增量游标。

## 4. 资源接口

首版资源集合：

```text
/api/v1/groups
/api/v1/assets
/api/v1/connection-profiles
/api/v1/credentials
/api/v1/ssh-host-keys
/api/v1/workspaces
/api/v1/sessions
/api/v1/audit-events
```

分组、资产、访问配置和工作区提供标准列表、详情、创建、更新、归档/删除操作。批量导入导出不属于第一阶段最小闭环。

### 凭据接口

- `GET /credentials` 和 `GET /credentials/{id}` 只返回元数据与 `has_secret`。
- `POST /credentials` 接收一次秘密并加密保存。
- `PUT /credentials/{id}/secret` 替换秘密并增加 `secret_version`，响应不回显秘密。
- `DELETE /credentials/{id}` 在仍被引用时返回 `409 RESOURCE_IN_USE`。
- `GET /vault/status` 返回状态和能力，不返回密钥信息。
- `POST /vault/unlock` 与 `POST /vault/lock` 使用受限请求体；密码字段不得进入访问日志。

### 主机密钥接口

- `GET /ssh-host-keys` 返回已信任指纹。
- 未知或变化的密钥由连接流程创建 challenge。
- `POST /ssh-host-key-challenges/{id}/approve` 显式批准。
- `POST /ssh-host-key-challenges/{id}/reject` 拒绝并终止等待会话。

challenge 有短时有效期且绑定目标、访问配置和观测到的公钥。批准变化指纹时必须同时提交用户已看到的旧、新 fingerprint，防止陈旧页面误批准。

## 5. 会话创建流程

1. 前端 `POST /api/v1/sessions`，提交 `connection_profile_id`、终端列数/行数和 `term`。
2. 后端创建 session，状态从 `created` 进入 `connecting`。
3. 如果主机密钥未知/变化，返回 `awaiting_host_key` 和 challenge 元数据；批准前不发送凭据。
4. 认证成功后状态变为 `active`。
5. 前端 `POST /api/v1/sessions/{id}/ticket` 获取一次性短时 ticket。
6. 前端连接 `/ws/v1/sessions/{id}/terminal`，指定子协议 `asm.terminal.v1`。
7. WebSocket 建立后 5 秒内，前端用第一条文本控制帧提交 ticket；通过后开始转发数据。
8. 关闭窗格时调用 `DELETE /api/v1/sessions/{id}` 或关闭 WebSocket；首版两者都会关闭远端 channel。

ticket 只保存在内存，绑定 session ID、允许的 Origin 和短 TTL；不放在 URL、日志或 `localStorage` 中，使用一次后立即失效。

## 6. 终端 WebSocket

### 6.1 帧类型

- 客户端 → 后端二进制帧：原始 stdin 字节。
- 后端 → 客户端二进制帧：远端 PTY 输出字节。
- 双向文本帧：UTF-8 JSON 控制消息。

认证完成前只允许 `authenticate` 控制帧。

### 6.2 控制消息

```json
{"type":"authenticate","ticket":"one-time-secret"}
{"type":"resize","columns":160,"rows":48,"sequence":12}
{"type":"ready","session_id":"uuid","state":"active"}
{"type":"status","state":"closing","reason":"user_requested"}
{"type":"exit","exit_code":0,"signal":null}
{"type":"error","code":"CONNECTION_TIMEOUT","message":"连接超时"}
{"type":"ping","nonce":"opaque"}
{"type":"pong","nonce":"opaque"}
```

终端创建默认 `term=xterm-256color`。列数、行数、单帧大小和消息频率必须限界；前端对 resize 防抖，后端只接受合法的最新序列。

### 6.3 背压与断开

- 每个会话使用有界输出队列，记录队列水位。
- 达到软上限时暂停读取或合并刷新；达到硬上限时以明确错误关闭会话，不允许无限占用内存。
- WebSocket 非正常断开后，首版关闭远端 channel 并将结果标记为 `interrupted`。
- 首版不承诺重连、输出回放或会话迁移。

## 7. HTTP 与 WebSocket 安全

- 默认只允许明确的 localhost Origin，不使用通配 CORS。
- 每次 WebSocket 升级严格校验 Origin、session 状态和一次性 ticket。
- 若引入 HTTP cookie，使用 `HttpOnly`、`SameSite=Strict`，生产同源时启用 `Secure`。
- API/WS 请求体大小、连接数、空闲时间和创建速率都要有限制。
- 访问日志屏蔽 Authorization、Cookie、ticket、vault 密码和 credential secret 字段。

## 8. 兼容性

- URL 主版本用于不兼容变化；同一主版本内新增可选字段必须保持向后兼容。
- WebSocket 通过 `asm.terminal.v1` 子协议协商。
- `bootstrap` 返回能力集，前端不得仅通过版本号猜测 RDP/VNC 是否可用。
- DTO 与数据库模型分离；数据库字段变化不应自动泄漏为 API 变化。
