# ADR-0007：协议适配器边界

- 状态：接受
- 日期：2026-08-09

## 背景

SSH 是终端字节流，RDP/VNC 是画面与输入事件。把三者强行塞入同一流接口会泄漏协议细节并限制后续实现。

## 决策

协议适配器只共享连接、关闭、状态和创建会话的生命周期。SSH 实现 `TerminalSession`；RDP/VNC 实现 `DisplaySession`。RDP/VNC 可以使用由 Python 后端监管的受控原生 sidecar。

## 后果

- 资产、访问配置、凭据和会话状态可复用，数据面保持类型安全。
- 前端工作区以 pane/session kind 分派渲染器。
- sidecar 不能绕过 vault、主机验证、审计或 Session Supervisor，也不能成为业务数据权威。
