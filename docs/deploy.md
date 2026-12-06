# 部署与迁移

这里以 Windows、PowerShell 和 Docker Desktop 的 Linux 容器为例。命令从仓库根目录运行。需要 Docker Compose、可用的镜像下载网络，以及 Git（用本地 OpenSeek ZIP 时可跳过源码克隆）。先确认[宿主端口](architecture.md#服务地址)未占用。首次建议只接 T2；T0 另按 [WorkBuddy 接入](workbuddy-t0.md)操作。

## 首次部署

1. 准备本机配置并启动服务：

   ```powershell
   .\stack\scripts\bootstrap.ps1
   ```

   脚本准备 `stack/.env` 和 `.sidecars/openseek/`，保留已有配置。`-NoStart` 只准备文件，仍可能下载源码；已有可信源码 ZIP 时用 `-OpenSeekZip`。默认先启动 `new-api`；只在检测到非占位的 DeepSeek 会话值时尝试启动 OpenSeek，脚本不会验证会话是否有效。

2. 如果 OpenSeek 尚未启动或会话已失效，登录自己的 DeepSeek 网页账号，在浏览器开发者工具的本地存储中查找当前站点的 `userToken`，复制后在本机运行：

   ```powershell
   .\stack\scripts\set-token-from-clipboard.ps1
   .\stack\scripts\restart-openseek.ps1
   ```

   写入脚本会覆盖 `.sidecars/openseek/.env`。已有其他环境变量时，直接编辑其中的 `token=` 项，不要覆盖整份文件。如仅更新令牌且本机已有镜像，可在重建脚本后加 `-NoBuild`；源码或 `config.json` 有变更时要重建镜像。模型列表能响应不代表上游对话已通过。

3. 打开 [new-api 管理页面](http://127.0.0.1:33101)，首次先创建管理员。在面板添加 T2 渠道：类型 `OpenAI`，代理地址 `http://openseek:2666`（不含 `/v1`），Key 用 `sk-dummy` 占位。模型至少加入 `auto` 和 `deepseek-chat`，将 `auto` 映射到 `deepseek-chat`，优先级填 `20`；保证渠道分组与客户端令牌可访问的分组匹配，再执行渠道测试。

4. 在面板创建客户端令牌，复制后运行 `.\stack\scripts\save-client-key.ps1` 保存到 `stack/client-key.txt`。这是 **new-api 的令牌**，不是 DeepSeek 网页令牌。使用现有实例时，无需每次创建新令牌。

## 端到端验收

```powershell
.\stack\scripts\test-gateway.ps1 -Model auto
.\stack\scripts\test-gateway.ps1 -Model auto -Stream
.\stack\scripts\test-gateway.ps1 -Model auto -TestTools
```

三条会发真实请求。分别确认有有效对话内容、流式能收到内容帧、非流式工具测试明确打印工具名。脚本即使打印 `tool_calls: 未返回` 也可能正常退出，不能按退出码判定工具调用通过。再看网关日志，确认请求确实命中预期渠道。通过后才给客户端设置 Base URL `http://127.0.0.1:33101/v1`、new-api 令牌和已经验收的模型名（如 `auto`）。

| 现象 | 先查什么 |
|---|---|
| 访问不到网关 | Docker 是否启动，`new-api` 容器状态和宿主端口是否正确 |
| 渠道连接失败或 404 | 检查上游容器、容器内渠道地址、路径和实际模型名 |
| 网关 401/403 | 核对客户端令牌及其可访问分组；不要换成上游凭据 |
| OpenSeek 返回 `INVALID_TOKEN` | 刷新自己的网页会话并重建 OpenSeek，然后重跑对话 |
| 有对话、无工具响应 | 检查网关日志中命中的渠道，核对上游模型的 `tool_calls`，不要只看 HTTP 200 |

## 迁移现有实例

1. 停止源机器上要迁移的相关容器，做一致性备份。按[安全与凭据](security.md#备份与轮换)保留必需文件。记录现用镜像版本和 OpenSeek 源码版本，不要把换机器和升级第三方组件合在一次操作里。
2. 在目标机器检出仓库，**先恢复文件，再启动容器**。`stack/.env` 随 `data/new-api/` 恢复。启用 T2 时，先准备相同版本的源码，恢复 `.sidecars/openseek/.env` 和自定义 `config.json`（如有）；启用 T0 时先恢复 `data/workbuddy/`，确认 `config.json` 是文件，再运行 `init-workbuddy.ps1` 同步本地自检 Key，不要加 `-Force`。
3. 先单独启动 `new-api` 并核对数据，再只启动原先启用的上游。已有客户端令牌可安全迁移或在面板重发，随后按上面的端到端步骤复测：

   ```powershell
   docker compose --env-file stack/.env -f stack/docker-compose.yml up -d new-api
   # 原实例启用 T2 时：
   .\stack\scripts\restart-openseek.ps1
   # 原实例启用 T0 时：
   .\stack\scripts\restart-workbuddy.ps1
   ```

迁移失败时先保留原实例和备份，检查恢复的配置与版本；不要运行会覆盖本地配置的初始化命令来碰运气。
