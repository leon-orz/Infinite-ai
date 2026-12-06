# 路线图

> **核心决策（2026-12-04）**：保留 `new-api` 为唯一入口，按「`T0 WorkBuddy/CodeBuddy → T1 云厂商 → T2 OpenSeek 网页反代 → T3 DeepSeek 官方 API`」四层兜底推进；`magpie` 与意图路由留到二期评估，不进主链路。

## 1. 架构决策汇总（2026-12-04）

| 项 | 决策 |
|---|---|
| 唯一入口 | `new-api`（`http://127.0.0.1:33101/v1`），客户端只需配一个 base URL 和一个令牌 |
| 四层兜底 | `T0` WorkBuddy/CodeBuddy sidecar → `T1` 腾讯云/阿里云/火山引擎（HTTPS 直连）→ `T2` OpenSeek 网页反代 → `T3` DeepSeek 官方 API |
| 统一模型名 | `auto`：所有支持工具调用（`tool_calls`）的渠道（T0 → T1 支持工具的主力模型 → T2 → T3）；`chat`：仅用于不支持工具调用的纯对话兜底渠道 |
| T0 sidecar 选型 | `misakano7545/workbuddy2api-panel`（维护中）；不用已停更的 `linguo2625469` 版（详见 [sidecars.md](sidecars.md)） |
| 明确不做 | Magpie 接管主链路、意图路由、sub2api、workbuddy-manager、流式无缝续写、现阶段自研网关 |

**理由**：

- `new-api` 已经验证，DSH 仅需切换 `baseURL` 与模型名，改动最小。
- Magpie 每 30 秒重写 DSH 配置（`KeepDshWired`），会与 `cc-switch` 或手改冲突。
- 意图路由对编码 Agent 收益有限，且每轮多一次分类调用延迟。
- 腾讯/阿里/火山均提供 OpenAI 兼容端点，可直接配置为 `new-api` 渠道，无需额外 sidecar。

## 2. 阶段 0：环境与凭证准备

- [ ] 确认本机 Docker Desktop 已安装、已启动且 `docker` 命令在 `PATH` 中可用。
- [ ] 准备本地运行栈：若为新机器执行 `.\stack\scripts\bootstrap.ps1`，若迁移旧环境按 [deploy.md](deploy.md) 恢复 `data/new-api` 与 `.env`。
- [ ] 确认 DSH 配置管理方式（统一走 `cc-switch` 或直接管理 `~/.dsh/profiles/web/cordis.patch.yml`，二选一避免覆盖），并先备份 `cordis.patch.yml`。
- [ ] 准备 T1 三家云厂商（腾讯混元、阿里百炼、火山方舟）API Key，并补充/运行直连验证脚本（curl 或 PowerShell）各验证一次。

**验收**：Docker 正常、`new-api` 在 `33101` 可访问、三家云厂商 API 直连各返回一次 HTTP 200。

## 3. 阶段 1：T1 云厂商 + T2 OpenSeek + DSH 切换

- [ ] 在 `new-api` 添加 **腾讯混元** 渠道（OpenAI 类型，base URL 参考 `https://api.hunyuan.cloud.tencent.com`，以阶段 0 实测为准）。
- [ ] 在 `new-api` 添加 **阿里百炼** 渠道（base URL 参考 `https://dashscope.aliyuncs.com/compatible-mode` 或业务空间专属域名，验证 `new-api` 拼接 `/v1/chat/completions` 是否 404）。
- [ ] 在 `new-api` 添加 **火山方舟** 渠道（base URL 参考 `https://ark.cn-beijing.volces.com/api/v3`，需实测 `new-api` 路径拼接规则，必要时使用自定义完整路径或对应渠道类型）。
- [ ] 刷新 OpenSeek：获取新的 DeepSeek 网页 `userToken` → `set-token-from-clipboard.ps1` → `restart-openseek.ps1`，并复测 `33101`/`33266` 端口链路。
- [ ] 在 `new-api` 配置统一模型名 `auto`（映射到 T1 支持工具调用的主力模型与 T2 `deepseek-chat`）并设置优先级（T1 高于 T2）；可选配置 `chat` 给纯对话渠道。
- [ ] 扩展 `stack/scripts/test-gateway.ps1` 支持 `-Model` 参数（如测试 `auto`）。
- [ ] 切换 DSH 指向 `http://127.0.0.1:33101/v1`，默认模型指向 `auto`；若网关拒收请求，按 DSH 文档补充 `compat.supportsDeveloperRole: false`、`compat.maxTokensField: max_tokens`。

**验收**：DSH 新会话经 `auto` 正常对话且工具调用正常；手动禁用优先级最高的 T1 渠道后，请求自动落到下一渠道并返回 200。

## 4. 阶段 2：T0 WorkBuddy sidecar

- [ ] 将 `ghcr.io/misakano7545/workbuddy2api-panel:latest` 纳入 `stack/docker-compose.yml`（宿主端口 `127.0.0.1:33863`，与 `new-api` 共享 compose 网络），并同步更新 [architecture.md](architecture.md) 与 [security.md](security.md)。
- [ ] 严格按风控规则**只加 1 个** WorkBuddy 账号，在面板确认额度与状态。
- [ ] 在 `new-api` 添加 T0 渠道（优先级高于 T1）：
  - **同 compose 网络（推荐）**：代理地址填容器服务名（如 `http://workbuddy:<容器端口>`，不带 `/v1`）。
  - **独立运行在宿主机**：代理地址填 `http://host.docker.internal:33863`（**不要填 `127.0.0.1:33863`**，`new-api` 在容器内访问 `127.0.0.1` 会连到自身导致失败）。
- [ ] 用 DSH 经 `auto` 跑一轮真实编码任务，必须触发 `tool_calls`。

**验收**：真实任务返回 `tool_calls` 并完整走完；WorkBuddy 面板可见账号与额度变化。

## 5. 阶段 3：T3 官方保底 + 兜底调优

- [ ] 在 `new-api` 添加 DeepSeek 官方 API 渠道，优先级设为最低（T3），映射到 `auto`。
- [ ] 逐层手动禁用渠道，验证 `T0 → T1 → T2 → T3` 完整回落顺序，记录各层真实错误码与切换耗时。
- [ ] 按实测结果调整 `new-api` 的渠道优先级、重试次数、自动禁用/冷却策略。
- [ ] 可选：评估接入 `workbuddy-auto-signin` 做单号日常签到/保号。

**验收**：任意上游单点失效时均能按 T0→T3 顺序自动回落，且 `new-api` 日志可追溯。

## 6. 二期规划（不进本轮）

- [ ] **Magpie A/B 实验**：在独立 DSH profile 或独立 `DSH_HOME` 下验证路由组、WorkBuddy 社区插件与本地脱敏，不触碰 `web` 主 profile（详见 [magpie.md](magpie.md)）。
- [ ] **意图路由**：仅当真实使用日志证明有必要时，在 DSH 与 `new-api` 之间加薄代理（参考 [magpie.md](magpie.md#5-实现原理2026-12-04-源码研读)）。
- [ ] **Trae 接入**：待确认可用账号数与 `tool_calls` 稳定性后再评估接入。

## 7. 明确不做

- 多用户、计费、支付、发卡。
- 批量注册账号、绕过平台付费额度。
- 让 Magpie 接管主 DSH 配置。
- 部署 `sub2api`、`workbuddy-manager`。
- 流式中断后的无缝续写（当前验收标准为「该轮请求最终成功」）。
- 现阶段自研网关或提前创建空脚手架。

## 8. 历史已完成：Phase 1（2026-11-27）

- [x] `new-api` Docker 启动与初始化。
- [x] `OpenSeek` Docker 镜像构建与启动。
- [x] `new-api` 渠道 1 测试通过（经容器网络 `openseek:2666`）。
- [x] 客户端令牌创建与 `test-gateway.ps1` 验证。
- [x] 流式输出与 `tool_calls` 验证。
- [x] 干净克隆 + `bootstrap.ps1 -NoStart` 跨机器部署准备验证。

## 9. 开放问题（待实测确认）

1. **云厂商 URL 拼接**：阿里百炼（`/compatible-mode`）与火山方舟（`/api/v3`）在 `new-api` 中默认拼接 `/v1/chat/completions` 时是否 404，需在阶段 0/1 实测确认正确渠道类型或 URL 写法。
2. **自动熔断与恢复**：`new-api` 在上游 429/500/超时后的自动禁用与自动恢复行为是否满足编码 Agent 场景。
3. **WorkBuddy 上游风控**：单号小流量下的稳定性与 `x-device-token` 有效期。
4. **Trae 可行性**：可用账号数量及 `tool_calls` 兼容性尚未实测。
