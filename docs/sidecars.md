# 外部 sidecar 说明

## 1. 什么是 sidecar

sidecar 是独立容器或进程，负责把某个平台（DeepSeek 网页版、WorkBuddy、Trae 等）的登录态与私有协议封装成 OpenAI 兼容接口。`new-api` 只把它当作一个普通上游渠道。

```text
new-api ──> sidecar ──> 平台账号/网页
```

好处：反代/登录/协议转换的易变逻辑隔离在 sidecar 中，平台变动时只换 sidecar，不动 `new-api` 与客户端；多账号与号池也由 sidecar 内部自行管理。

## 2. 当前（T2）：OpenSeek

- **项目**：[reth-team/OpenSeek](https://github.com/reth-team/OpenSeek)
- **作用**：DeepSeek 网页版 → OpenAI 兼容 API（支持 SSE、PoW、DSML 工具调用）。
- **源码位置**：`.sidecars/openseek`（gitignore）。
- **镜像与容器**：Dockerfile 位于 `stack/openseek/Dockerfile`；容器名 `openseek`，宿主调试端口 `127.0.0.1:33266`，`new-api` 通过容器网络 `http://openseek:2666` 访问。
- **配置与模型**：`.sidecars/openseek/.env` 存 `token=`；`.sidecars/openseek/config.json` 存全局 `thinking_enabled`；模型为 `deepseek-chat`、`deepseek-reasoning`。
- **限制**：单账号、不支持图片、思考为全局开关、无号池面板、网页 token 会过期。

## 3. 阶段 2（T0）：WorkBuddy / CodeBuddy 国内

> 2026-12-04 研读 8 个仓库源码后的选型结论；调研克隆若在 `.sidecars/research/`（gitignore）可随时清理。

| 项目 | 形态 | 面板/号池 | 工具调用 | 结论 |
|---|---|---|---|---|
| [misakano7545/workbuddy2api-panel](https://github.com/misakano7545/workbuddy2api-panel) | Go，Docker | 多账号池 | OpenAI + Anthropic | **T0 首选**（维护中） |
| [maiphucgiang/codebuddy2api](https://github.com/maiphucgiang/codebuddy2api) | Python/FastAPI | 多账号 | 支持 + MCP/搜索 | 备选 |
| [EchoPing07/Buddy-2API-Go](https://github.com/EchoPing07/Buddy-2API-Go) | Go 单二进制 | 单活动账号面板 | OpenAI Chat | 仅适合最小验证 |
| [linguo2625469/workbuddy2api-panel](https://github.com/linguo2625469/workbuddy2api-panel) | Go，Docker | 多账号池 | 支持 | **已停更（2026-10-21），不用** |
| [ithtelab/workbuddy-manager](https://github.com/ithtelab/workbuddy-manager) | Next.js + FastAPI | 运营面板 | 管上游 | 暂缓（面向多人/多密钥） |
| [88lin/workbuddy-auto-signin](https://github.com/88lin/workbuddy-auto-signin) | Python 脚本 | 无 | 无 API | 仅作签到/养号辅助 |
| [Wei-Shaw/sub2api](https://github.com/Wei-Shaw/sub2api) | Go + Vue + PG + Redis | 用户/计费/支付 | 多协议 | 不适合（与非目标冲突） |

其他历史候选（未在 2026-12-04 深入研读）：[Zhengyuuuui/workbuddy2api](https://github.com/Zhengyuuuui/workbuddy2api)（Python/uv，支持 DSML）、[3304711297/workbuddy2api](https://github.com/3304711297/workbuddy2api)（Tauri 桌面版）、[yuan240324/workbuddy-openai-proxy](https://github.com/yuan240324/workbuddy-openai-proxy)（Node.js）。

**落地要点**：

- 阶段 2 计划端口 `127.0.0.1:33863`，推荐直接并入 `stack/docker-compose.yml` 与 `new-api` 共享容器网络。
- 国内 WorkBuddy 的 `x-device-token` 一设备一账号，先严格单号接入（详见 [security.md](security.md)）。

## 4. 远期候选：Trae 国内

| 项目 | 形态 | 面板/号池 | 工具调用 | 备注 |
|---|---|---|---|---|
| [shuishuipingan/trae2api-hub](https://github.com/shuishuipingan/trae2api-hub) | Python/Docker | 面板 + 号池 | 需实测 | 额度预警/自动降级 |
| [autumnsentiment/Trae2api-cn](https://github.com/autumnsentiment/Trae2api-cn) | Python | 多账号轮询 | 明确支持 tool calling | 工具优先场景候选 |

## 5. 接入 `new-api` 规范

1. **网络地址（关键）**：
   - sidecar 与 `new-api` 在同一 Docker compose 网络：填容器服务名，如 `http://openseek:2666`。
   - sidecar 独立运行在 Windows 宿主机：填 `http://host.docker.internal:<port>`。
   - **禁止**在 `new-api` 渠道代理地址里填 `127.0.0.1:<port>`（容器内 `127.0.0.1` 指向 `new-api` 自身）。
2. **`new-api` 渠道配置**：
   - 类型：`OpenAI`。
   - 代理地址：**不带 `/v1`**（`new-api` 自动拼接 `/v1/chat/completions`）。
   - 密钥：sidecar 要求的 API Key，不校验则填 `sk-dummy`。
   - 模型：以 sidecar 的 `/v1/models` 返回为准，再按需映射到统一模型名 `auto`。

## 6. 号池边界与合规

- **边界**：sidecar 管理内部账号池、额度与冷却；`new-api` 只管渠道级状态、令牌、日志与跨渠道优先级。
- **许可**：第三方项目 LICENSE 各异（MIT / LGPL / AGPL 等），本地自用一般可行，复用代码或对外分发前须核对许可。
- **隔离**：所有第三方源码放 `.sidecars/`（不入库）；升级前备份 `.env` 与账号数据。
