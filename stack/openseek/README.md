# OpenSeek 镜像

[Dockerfile](Dockerfile) 与 [Dockerfile.dockerignore](Dockerfile.dockerignore) 随本仓库维护；构建上下文为 `.sidecars/openseek/`，源码来自第三方 [OpenSeek](https://github.com/reth-team/OpenSeek)。保留所用源码版本，重新部署时用同一版本，而不是默认换到上游最新代码。

网页会话令牌通过 `.sidecars/openseek/.env` 在运行时传入，不应写进镜像。自定义 `config.json` 属于构建上下文，修改后须重建镜像；它也应随已有实例备份。部署、会话更新和端到端验证见[部署与迁移](../../docs/deploy.md)。
