# 仓库结构

本仓库维护本地网关的容器编排、运维脚本和使用文档；不包含 `new-api` 或各上游服务的源码。阶段与验收结果只记录在[运行状态](current-state.md)。

| 目录 | 内容 |
|---|---|
| [docs/](README.md) | 跨模块的架构、操作与验收文档 |
| [stack/](../stack/README.md) | 运行栈入口，[Compose](../stack/docker-compose.yml) 与[环境模板](../stack/.env.example) |
| [stack/scripts/](../stack/scripts/README.md) | PowerShell 运维脚本；脚本用 `$PSScriptRoot` 找仓库内文件 |
| [stack/openseek/](../stack/openseek/README.md) | OpenSeek 镜像定义，不含上游源码 |
| [stack/workbuddy/](../stack/workbuddy/README.md) | WorkBuddy 受版本控制的配置模板 |
| `.sidecars/` | 部署时准备的第三方源码与本地配置，不提交 |
| `data/` | 容器持久化数据，不提交 |

改编排或脚本时，同步更新受影响的操作指南；不要把实际密钥或运行日志写入文档。协作约定以 [AGENTS.md](../AGENTS.md) 为准。
