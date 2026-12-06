# Infinite-ai

本地 AI 网关。客户端通过同一个 OpenAI Chat Completions 兼容入口访问已配置的上游，不需要各自处理登录和模型映射。

- **了解项目**：[项目需求与功能设计](docs/requirements.md)。看要解决的问题、功能范围和验收标准。
- **开始部署**：[Windows 部署与迁移](docs/deploy.md)。先验证 `new-api` 与 OpenSeek，再按需接入 [WorkBuddy](docs/workbuddy-t0.md)。
- **查看进度**：[运行状态与验收顺序](docs/current-state.md)。历史通过的链路、已配置但未联调的功能和计划项分开记录。
- **查看全部文档**：[文档索引](docs/README.md)。

运行定义和脚本位于 [stack/](stack/README.md)。运行数据、第三方源码与密钥不入库，见[安全与凭据](docs/security.md)。

## 许可证

本项目原创内容以 [MIT 许可证](LICENSE)发布，允许使用、修改和再分发，须保留版权和许可声明。第三方组件及随仓库分发的材料保留其原许可，见[第三方来源与许可证](THIRD-PARTY-NOTICES.md)。
