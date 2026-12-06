# 运行栈

这里维护 `new-api`、OpenSeek 和可选的 WorkBuddy 的本地 Compose 编排。不在这里复制操作流程：

- [首次部署、T2 验收与迁移](../docs/deploy.md)
- [WorkBuddy 配置、登录与接入](../docs/workbuddy-t0.md)
- [宿主端口、容器地址和渠道规则](../docs/architecture.md)
- [脚本索引](scripts/README.md)

修改编排时以 [docker-compose.yml](docker-compose.yml) 为准。环境变量参考 [.env.example](.env.example)，实际值保存在被忽略的 `stack/.env`。组件文件见 [OpenSeek 镜像](openseek/README.md)和 [WorkBuddy 配置模板](workbuddy/README.md)。
