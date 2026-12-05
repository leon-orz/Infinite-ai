# 当前状态

更新时间：2026-12-04（晚）

> 2026-11-27 17:20 复测：`test-gateway.ps1` 返回 500 `Stream error: INVALID_TOKEN`。链路结构正常，DeepSeek 网页 token 已过期/失效。重新登录 `chat.deepseek.com` 取新 `userToken`，运行 `set-token-from-clipboard.ps1` + `restart-openseek.ps1` 后即可继续。
>
> 2026-12-03：仓库整理，`docs/` 与 `stack/` 首次提交并推送。**本次只做文档/代码整理，未重新运行链路验证**，运行态仍以 2026-11-27 的复测为准。
>
> 2026-12-04：文档与脚本注释整理；**未复测链路**（当时 Docker Desktop 未运行），运行态仍以 2026-11-27 复测为准。
>
> 2026-12-04（晚）：研读 8 个 sidecar/网关仓库并确定四层兜底方案（见 [roadmap.md](roadmap.md) 的「2026-12-04 决策」）；**未改任何配置、未启动服务**。研究用仓库已 clone 到 `.sidecars/research/`（gitignore，约 460 MB），可随时清理。Docker Desktop 仍未运行，OpenSeek token 仍为过期状态，DSH 仍走 SoleAPI。
>
> 2026-12-06：宿主端口调整——new-api `3001`→`33101`、openseek `2666`→`33266`（容器内端口不变），全文与历史记录里的端口已按新值书写。

## 1. 一句话

DeepSeek 网页版这条链路已经跑通（token 需刷新），OMP 已接入；DSH 还没切，WorkBuddy/Trae 还没接。2026-12-04 决定：new-api 作唯一入口，按 T0→T1→T2→T3 四层兜底推进。

## 2. 已验证

| 项目 | 结果 |
|---|---|
| new-api 首页 | `http://127.0.0.1:33101` 返回 200 |
| OpenSeek 模型 | `/v1/models` 返回 `deepseek-chat`、`deepseek-reasoning` |
| 直连 OpenSeek 聊天 | 成功返回 `OK` |
| new-api 渠道 1 测试 | 成功，约 18.76s |
| new-api 客户端令牌 | `omp-dsh` 已创建，`stack/scripts/test-gateway.ps1` 曾成功（约 22.11s）；17:20 复测因 token 失效返回 500 |
| 流式 | 可用，首字延迟大约 21–38 秒 |
| 工具调用 | 带 `tools` 的请求返回 `tool_calls`（`get_weather` 测试） |
| OMP | 已接通：`local-gateway/deepseek-chat:high` → `http://127.0.0.1:33101/v1` |
| DSH | 未切换，仍走 `cc-switch-sole-api` |
| 跨机器部署准备 | 干净克隆 + `bootstrap.ps1 -NoStart` 验证通过；生成 `stack/.env`、sidecar `.env/.dockerignore`；镜像无 `.env`/`.venv` |

## 3. OMP 配置现状

用户通过 cc-switch 管理，仓库不直接改。

- `~/.omp/agent/config.yml`：`default: local-gateway/deepseek-chat:high`
- `~/.omp/agent/models.yml`：`local-gateway.baseUrl = http://127.0.0.1:33101/v1`
- 当前元数据是从旧 provider 抄过来的：`contextWindow: 1048576`、`maxTokens: 393216`、`reasoning: true`。
- 建议改成 `contextWindow: 131072`、`maxTokens: 8192`、`reasoning: false`，减少超大 prompt 和超时。
- new-api 日志能看到 `token_name: omp-dsh`、`channel_id: 1`、`model: deepseek-chat` 的 200 请求。

## 4. 已知问题

- **首字慢**：DeepSeek 网页版经 OpenSeek 大约 20–38 秒；OMP 日志里有几次 15 秒左右 `client_gone`（OMP 主动取消）。
- **OpenSeek 限制**：单账号、不支持图片、思考由 `.sidecars/openseek/config.json` 的全局 `thinking_enabled` 控制。
- **new-api 只到渠道级**：能看到渠道、令牌、日志、响应时间，看不到 sidecar 内部账号池/余额；号池要在 WorkBuddy2API/Trae2API 面板看。
- **没有官方付费兜底**：当前只有 DeepSeek 网页版；如果 OpenSeek 或网页账号失效，没有自动降级到官方 API。
- **DSH 仍走 SoleAPI**：用户尚未切到本地网关。
- **DeepSeek 网页 token 会过期**：17:20 出现 `INVALID_TOKEN`；需要重新登录网页版取新 `userToken`，更新 `.sidecars/openseek/.env` 后重建 openseek。
- **跨机器部署仍需手动**：bootstrap 只准备环境；new-api 管理员/渠道/令牌、OMP/DSH 配置要手动做。
- **T0/T1/T3 均未接入**：WorkBuddy sidecar、腾讯云/阿里云/火山引擎渠道、DeepSeek 官方渠道都还没有。
- **magpie 不接管主链路**：结论与源码原理见 [magpie.md](magpie.md)；二期用独立 profile 做 A/B。

## 5. 关键文件

- `stack/docker-compose.yml`：new-api + openseek。
- `stack/.env`：new-api 的 `SESSION_SECRET`（gitignore）。
- `.sidecars/openseek/.env`：DeepSeek 网页 token（gitignore）。
- `stack/client-key.txt`：new-api 的 `omp-dsh` 令牌（gitignore）。
- `stack/scripts/`：运维脚本。
- `stack/README.md`：运行手册。

## 6. 下一步（交接）

见 [roadmap.md](roadmap.md) 的「2026-12-04 决策」与阶段 0–3。回家继续时从阶段 0 开始：

1. 启动 Docker Desktop；备份 `~/.dsh/profiles/web/cordis.patch.yml`。
2. 阶段 1：接腾讯云/阿里云/火山引擎三个 new-api 渠道；修 OpenSeek token；建统一模型名 `auto`；DSH 切到 `http://127.0.0.1:33101/v1`。
3. 阶段 2：部署 misakano 版 WorkBuddy panel，只加 1 号，接 new-api，验证 `tool_calls`。
4. 阶段 3：加 DeepSeek 官方渠道，逐层验证 T0→T1→T2→T3 回落。

研究用仓库在 `.sidecars/research/`（gitignore，可删）；不要提交。
