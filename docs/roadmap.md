# 路线图

> 2026-12-04 决策：保留 new-api 为唯一入口，按「T0 WorkBuddy/CodeBuddy → T1 云厂商 → T2 网页反代 → T3 官方 API」四层兜底；magpie 与意图路由进入二期评估，不进主链路。

## 2026-12-04 决策

| 决定 | 内容 |
|---|---|
| 入口 | new-api（`127.0.0.1:33101`）唯一入口、一个令牌；客户端只配一个 base URL |
| 分层 | T0 WorkBuddy/CodeBuddy sidecar → T1 腾讯云/阿里云/火山引擎（直连）→ T2 OpenSeek 网页反代 → T3 DeepSeek 官方 API |
| 模型名 | `auto`（支持工具调用：T0/T2/T3）；`chat`（纯对话兜底，弱渠道） |
| T0 sidecar | `misakano7545/workbuddy2api-panel`（维护中）；不用已停更的 `linguo2625469` 版 |
| 不做 | magpie 接管主链路、意图路由、sub2api、workbuddy-manager、流式无缝续写 |

理由：

- new-api 已跑通，DSH 当前就是 `openai-completions`，改 `baseURL` 即可，改动最小；
- magpie 每 30 秒重写 DSH 配置，与 cc-switch/手改冲突；WorkBuddy 接入依赖社区插件；
- 意图路由对编码 Agent 收益低，且每轮多一次模型调用；
- 腾讯/阿里/火山的 OpenAI 兼容端点可直连 new-api，不必再加 sidecar。

## 阶段 0：准备

- [ ] 启动 Docker Desktop。
- [ ] 备份 DSH 配置：`Copy-Item ~/.dsh/profiles/web/cordis.patch.yml ~/.dsh/profiles/web/cordis.patch.yml.bak`。
- [ ] 三家 key 各用 curl 验证一次（脚本由 Agent 提供）。

验收：三家各返回一次 200。

## 阶段 1：T1 + T2 + DSH 切换

- [ ] new-api 建腾讯混元渠道（OpenAI 类型，base URL 取 `https://api.hunyuan.cloud.tencent.com`）。
- [ ] new-api 建阿里百炼渠道（`https://dashscope.aliyuncs.com/compatible-mode` 或业务空间专属域名，以 curl 验证为准）。
- [ ] new-api 建火山方舟渠道（base URL 以控制台/文档为准，常见 `https://ark.cn-beijing.volces.com/api/v3`）。
- [ ] 修 OpenSeek：取新 `userToken` → `set-token-from-clipboard.ps1` → `restart-openseek.ps1`。
- [ ] new-api 建统一模型名 `auto`，映射到各渠道实际模型。
- [ ] 备份后改 DSH `cordis.patch.yml`：`llm-pi-ai` 的 `baseURL` 指向 `http://127.0.0.1:33101/v1`，`agent-default-model` 指向 `auto`。
- [ ] 若网关拒绝请求，按 DSH 文档加 `compat.supportsDeveloperRole: false`、`compat.maxTokensField: max_tokens`。

验收：DSH 新会话经 `auto` 正常对话；手动禁用腾讯渠道后，请求落到下一渠道并返回 200。

## 阶段 2：T0 WorkBuddy

- [ ] 部署 misakano 版 panel（`ghcr.io/misakano7545/workbuddy2api-panel:latest`，`127.0.0.1:33863`）。
- [ ] 只加 1 个 WorkBuddy 号；面板确认额度。
- [ ] new-api 加 T0 渠道（`http://127.0.0.1:33863`，不带 `/v1`）。
- [ ] 用 OMP 发一个必须触发工具调用的任务；DSH 跑一轮真实任务。

验收：返回 `tool_calls`；面板能看到号/额度；一轮任务走完不中断。

## 阶段 3：T3 + 调优

- [ ] 加 DeepSeek 官方 API 渠道，优先级最低。
- [ ] 逐层禁用渠道，验证 T0→T1→T2→T3 回落顺序，记录实际错误码。
- [ ] 按实测调整渠道优先级/冷却；观察 new-api 日志。
- [ ] 可选：用 `workbuddy-auto-signin` 保号/签到。

验收：逐层可回落，日志可追溯。

## 二期（不进本轮）

- [ ] magpie：独立 profile / 独立 `DSH_HOME` 做 A/B，不碰 `web` 主 profile；验证 WorkBuddy 插件与 `order` 路由组。
- [ ] 意图路由：仅当真实流量证明有价值时，在 DSH 与 new-api 之间加一个薄代理；原理见 [magpie.md](magpie.md#5-实现原理2026-12-04-源码研读)。
- [ ] 流式无缝续写：不做，验收标准为「该轮请求最终成功」。

## 明确不做

- 多用户/计费/支付/发卡；
- 批量注册账号、绕过平台付费额度；
- 让 magpie 接管 DSH/OMP 配置；
- sub2api、workbuddy-manager；
- 现阶段自研网关。

## Phase 1（已完成，历史记录）

- [x] new-api Docker 启动（33101）。
- [x] OpenSeek Docker 启动（33266）。
- [x] new-api 渠道 1 测试通过。
- [x] 客户端令牌 `omp-dsh` 创建。
- [x] OMP 接通并对话。
- [x] 流式 + 工具调用验证。

验收：OMP 能通过本地网关返回流式回复和 `tool_calls`。

## 开放问题

- 阿里/火山在 new-api 的地址拼接是否 404（需实测）。
- new-api 的自动禁用/恢复是否按预期工作。
- WorkBuddy 上游风控；先单号、小流量。
- Trae 有几个号、工具调用是否可用。
