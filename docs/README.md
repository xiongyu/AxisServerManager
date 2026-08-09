# 方案文档

本目录是 Axis Server Manager 的产品与技术事实来源。代码实现与这里发生冲突时，应先确认是实现偏离还是方案已经变更；涉及跨模块边界的变化需要同步更新文档和 ADR。

## 推荐阅读顺序

1. [`product-scope.md`](product-scope.md)：产品目标、用户流程、阶段范围与非目标。
2. [`architecture.md`](architecture.md)：系统边界、模块职责、启动流程和协议扩展方式。
3. [`data-model.md`](data-model.md)：资产、访问配置、凭据、主机密钥和工作区模型。
4. [`api-contract.md`](api-contract.md)：REST、WebSocket、错误和会话状态契约。
5. [`security.md`](security.md)：凭据库、SSH 信任、本地接口、日志与备份安全。
6. [`development.md`](development.md)：计划中的代码结构、环境、脚本和质量门禁。
7. [`roadmap.md`](roadmap.md)：SSH、RDP、VNC 三阶段里程碑与验收标准。
8. [`adr/README.md`](adr/README.md)：已经固定的关键架构决策及其理由。

## 状态说明

- **已决定**：首版实现应遵循，变更需要 ADR。
- **候选**：推荐方向，仍需在实现或技术验证时确认。
- **路线图**：未来目标，不表示当前已经实现。
- **已实现**：代码和自动化检查均已落地。

当前仓库为方案与工程骨架初始化状态。除目录和开发脚本外，文档中描述的业务能力尚未实现。

## 维护规则

- API、数据结构、安全边界或启动方式变化时，同一提交更新对应文档。
- 文档示例不得包含真实 IP、域名、用户名、指纹、令牌、密码或私钥。
- 新建子目录时必须增加 `README.md` 说明用途。
- 已接受 ADR 不直接改写结论；新建 ADR 取代并建立链接。
