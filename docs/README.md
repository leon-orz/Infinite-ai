# Infinite-ai 文档

| 要做什么 | 从这里开始 |
|---|---|
| 了解项目要解决什么、包含哪些功能、怎样验收 | [项目需求与功能设计](requirements.md) |
| 在新机器部署、重建 OpenSeek，或迁移现有实例 | [部署与迁移](deploy.md) |
| 登录并验证可选的 WorkBuddy 上游 | [WorkBuddy 接入](workbuddy-t0.md) |
| 确认哪些已验证、哪些还不能依赖 | [运行状态与验收顺序](current-state.md) |
| 查服务地址、模型映射和上游优先级 | [架构与渠道](architecture.md) |
| 查密钥、备份和泄露处置 | [安全与凭据](security.md) |
| 找代码、模板和协作入口 | [仓库结构](stage-and-layout.md) |

[运行栈入口](../stack/README.md)和[脚本索引](../stack/scripts/README.md)用于定位具体实现。端口和挂载以 [Compose](../stack/docker-compose.yml) 为准，脚本参数以实现为准；历史验证不代表当前版本可用。完成一次联调后，更新运行状态及相关操作页，不在多个入口复制同一套步骤。
