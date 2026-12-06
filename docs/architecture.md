# 架构与组件关系

## 1. 目标与非目标

**目标**

- 在 Windows 本地提供一个 OpenAI 兼容入口，供 DSH 等客户端统一接入。
- 把多个上游来源（自有客户端账号、云厂商免费/低价额度、网页反代、官方付费 API）按优先级串起兜底。
- 先跑通成熟组件、再按需替换或自研；不提前构建空脚手架。
- 所有服务仅监听本机 `127.0.0.1`，不做公网服务。

**非目标**

- 多用户、计费、充值、发卡等运营级分发能力。
- 批量注册账号或绕过平台付费额度。
- 一次性覆盖所有平台和所有协议；现阶段自研网关。

## 2. 当前架构（Phase 1 已验证结构）

```text
┌──────────────┐
│     DSH      │  客户端（当前尚未切换，仍走外部配置）
└──────┬───────┘
       │ POST /v1/chat/completions
       ▼
┌──────────────────────────────┐
│ new-api    127.0.0.1:33101   │  总网关：渠道、令牌、优先级、重试、日志
│  channel 1: OpenSeek         │
└──────┬───────────────────────┘
       │ http://openseek:2666  (Docker 内部网络)
       ▼
┌──────────────────────────────┐
│ OpenSeek   127.0.0.1:33266   │  DeepSeek 网页版 sidecar
│  DeepSeek token / PoW / SSE  │  OpenAI 兼容接口，支持 tool_calls
└──────┬───────────────────────┘
       │
       ▼
   DeepSeek 网页版
```

当前运行栈只接入了 OpenSeek 单一上游；T0（WorkBuddy）、T1（云厂商）、T3（DeepSeek 官方 API）尚未接入。

## 3. 目标架构（四层兜底，2026-12-04 决策）

```text
DSH ──▶ new-api (127.0.0.1:33101/v1，统一模型名 auto / chat)
          ├─ T0: WorkBuddy/CodeBuddy sidecar（workbuddy:7863，容器网络）
          ├─ T1: 腾讯云混元 / 阿里云百炼 / 火山引擎方舟 (HTTPS 直连)
          ├─ T2: OpenSeek (http://openseek:2666，DeepSeek 网页反代)
          └─ T3: DeepSeek 官方 API (HTTPS 直连，付费保底)
```

## 4. 组件职责

| 组件 | 运行位置 | 职责 | 不负责 |
|---|---|---|---|
| DSH | 宿主机 | DeepSeek Harness 客户端，按 OpenAI 兼容协议发请求 | 不关心上游号池与回落策略 |
| new-api | Docker，`127.0.0.1:33101` | 唯一入口、渠道管理、客户端令牌、模型映射、优先级/重试、日志 | 不登录平台、不管理 sidecar 内部账号 |
| OpenSeek | Docker，`127.0.0.1:33266` | DeepSeek 网页版反代、PoW、SSE 转换、DSML 工具调用解析 | 单账号、无图片、思考为全局开关 |
| WorkBuddy panel（T0） | Docker，`127.0.0.1:33863` | WorkBuddy/CodeBuddy 账号池、额度面板、协议转换、`/mcp` | 已配置未联调；单号起步 |
| Trae2API（远期） | Docker/宿主机 | Trae 账号池与协议转换 | 尚未评估接入 |
| Magpie（二期备选） | 宿主机，`127.0.0.1:3425` | Agent 配置聚合、路由组、本地脱敏 | 不接管主链路，不替代反代 sidecar |

## 5. 端口登记表与容器通信规则

| 宿主地址 | 容器端口 | 服务 | 状态 | 说明 |
|---|---|---|---|---|
| `127.0.0.1:33101` | `3000` | `new-api` | 已登记 | 统一入口，落在本项目保留的 `33xxx` 段 |
| `127.0.0.1:33266` | `2666` | `openseek` | 已登记 | 宿主机调试端口；`new-api` 走容器网络 `http://openseek:2666` |
| `127.0.0.1:33863` | `7863` | `workbuddy`（T0） | 已配置，待联调 | compose `profile: workbuddy`；`new-api` 走容器网络 `http://workbuddy:7863` |
| `127.0.0.1:3425` | — | Magpie | 未安装 | 仅二期独立 profile 实验时使用 |
| `3000` | — | `word-demo-backend` | 外部占用 | 与本项目无关，避免冲突 |

**端口与网络规则**：

1. **统一 `33xxx` 段**：本项目宿主端口固定使用 `33xxx` 段，避开 `3000/5000/8000/5173` 等常用段及 Windows 动态端口段（`49152–65535`）；新增服务先在本表登记，再落入 `stack/docker-compose.yml`。
2. **仅绑本机**：所有端口只绑定 `127.0.0.1`，不暴露到局域网或公网（详见 [security.md](security.md)）。
3. **容器间互访禁止写 `127.0.0.1`**：`new-api` 运行在 Docker 容器内，在渠道代理地址中填 `127.0.0.1:<port>` 会指向 `new-api` 容器自身导致 `connection refused`。
   - 若 sidecar 与 `new-api` 在同一 compose 网络：使用服务名（如 `http://openseek:2666`）。
   - 若 sidecar 独立跑在 Windows 宿主机：使用 `http://host.docker.internal:<port>`。

## 6. 请求链路

1. 客户端（DSH）携带 new-api 令牌，向 `http://127.0.0.1:33101/v1/chat/completions` 发起请求。
2. `new-api` 校验令牌，按模型名（阶段 1 起为 `auto` / `chat`）与渠道优先级选择上游。
3. `new-api` 按上游类型转发：容器 sidecar 走内部网络，云厂商/官方 API 走 HTTPS。
4. 若上游返回错误（如 429/5xx/token 失效），`new-api` 按渠道重试与降级策略切换下一可用渠道。
5. `new-api` 记录渠道级日志并将结果以 OpenAI 兼容格式返回给客户端。

## 7. 关键边界

- **渠道级 vs 号池级**：`new-api` 只感知「渠道」，看不到 sidecar 内部账号数与剩余额度；号池管理与面板由各 sidecar 自身提供。
- **new-api 多密钥边界**：仅对官方/云厂商 API 渠道有效；sidecar 的上游账号由 sidecar 自身配置管理，`new-api` 传入的 key 不会切换 sidecar 内部账号。
- **协议边界**：当前仅验证了 OpenAI Chat Completions；Anthropic Messages 与 OpenAI Responses 尚未验证。
- **OpenSeek 能力边界**：不支持图片输入；思考模式由 `.sidecars/openseek/config.json` 的 `thinking_enabled` 全局控制，不能按模型名切换。

## 8. 选型理由：为什么是 new-api + sidecar

- `new-api` 成熟、Docker 部署轻量，原生具备渠道优先级、模型映射、令牌与请求日志，满足当前四层兜底诉求且对客户端改动最小。
- 反代与登录的易变逻辑隔离在 sidecar 中，通过 OpenAI 兼容协议与 `new-api` 解耦；平台风控或协议变动时只换 sidecar，不动客户端。
- 若二期需要更细粒度的账号级路由或本地脱敏，可独立评估 [magpie.md](magpie.md) 或自研面板，sidecar 无需重写。

相关文档：[current-state.md](current-state.md) · [roadmap.md](roadmap.md) · [sidecars.md](sidecars.md) · [../stack/README.md](../stack/README.md)
