# ADR-0004：REST 控制面与 WebSocket 数据面

- 状态：接受
- 日期：2026-08-09

## 背景

资产 CRUD 需要可缓存、可测试的请求/响应接口；终端输入输出和后续图形会话需要低延迟双向通道。

## 决策

业务 CRUD 和会话控制使用 `/api/v1` REST。每个活动终端窗格使用一个 `/ws/v1` WebSocket；二进制帧传输终端字节，JSON 文本帧传输控制消息。子协议从 `asm.terminal.v1` 开始版本化。

## 后果

- CRUD 与实时流职责清楚，首版避免复杂多路复用。
- WebSocket 必须实现 Origin/ticket 校验、有界队列、心跳和清理。
- RDP/VNC 可能需要独立 WebSocket 子协议或受控媒体通道，不能复用终端帧语义。
