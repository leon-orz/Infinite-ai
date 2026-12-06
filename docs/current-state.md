# 当前状态

更新时间：2026-12-06

## 1. 一句话结论

- **架构与底座**：`new-api` + `OpenSeek` 的运行栈结构、流式与工具调用已在 2026-11-27 跑通；2026-12-04 确定以 `new-api` 为唯一入口推进 `T0→T1→T2→T3` 四层兜底；2026-12-06 宿主端口已统一至 `33xxx` 段。
- **当前运行态**：**未运行 / 未验证（本机环境未就绪）**。DSH 尚未切换到本地网关；T0/T1/T3 均未接入。

## 2. 最近检查与变更记录

- **2026-12-06（本机只读检查）**：
  - 仓库工作区干净，单分支 `master` 与 `origin/master` 同步。
  - **本机环境**：当前终端 `PATH` 中未检测到 `docker` 命令；本地运行文件（`stack/.env`、`stack/client-key.txt`、`data/new-api`、`.sidecars/openseek`、`.sidecars/research`）在当前工作区均不存在（需确认 Docker Desktop 安装/启动状态，再执行 `bootstrap.ps1` 或迁移旧机器数据）。
  - **本次未启动服务、未跑链路测试**（运行态仍以 2026-11-27 历史复测记录为参考）。
- **2026-12-06（端口调整）**：宿主端口从 `3001`/`2666` 统一调整为 `33101`/`33266`（容器内端口不变），相关 compose、脚本与文档已同步；**改端口后尚未实际启动复测**。
- **2026-12-04（晚，调研决策）**：研读 8 个 sidecar/网关仓库源码，确定四层兜底方案（见 [roadmap.md](roadmap.md)）。
- **2026-11-27 17:20（最近一次链路复测）**：`test-gateway.ps1` 返回 `500 Stream error: INVALID_TOKEN`，链路结构正常但 DeepSeek 网页 token 已过期。

## 3. 历史已验证能力（2026-11-27，改端口后未复测）

| 项目 | 验证结果 | 备注 |
|---|---|---|
| new-api 首页 | HTTP 200 | 现已调整至 `http://127.0.0.1:33101`（待复测） |
| OpenSeek 模型列表 | `/v1/models` 返回 `deepseek-chat`、`deepseek-reasoning` | 现已调整至 `http://127.0.0.1:33266`（待复测） |
| 直连 OpenSeek 聊天 | 成功返回 `OK` | — |
| new-api 渠道 1 测试 | 成功，约 `18.76s` | 经容器网络 `http://openseek:2666` |
| 客户端令牌调用 | `test-gateway.ps1` 曾成功（约 `22.11s`） | 17:20 复测因网页 token 过期返回 500 |
| 流式输出 | 可用，首字延迟约 `21–38s` | 取决于 DeepSeek 网页版响应速度 |
| 工具调用 | 带 `tools` 请求成功返回 `tool_calls` | `get_weather` 测试用例 |
| 跨机器部署准备 | 干净克隆 + `bootstrap.ps1 -NoStart` 通过 | 生成 `stack/.env`、sidecar `.env`/`.dockerignore`；镜像检查 `NO_ENV`/`NO_VENV` |

## 4. 阻塞下一阶段的当前断点

1. **本机 Docker 与运行栈未就绪**：当前工作区缺少 `docker` 命令（未安装或未入 PATH），且缺少 `stack/.env`、`data/new-api`、`.sidecars/openseek` 等本地运行文件。
2. **DeepSeek 网页 token 单点过期**：旧 token 已在 2026-11-27 失效，启动 OpenSeek 前需重新获取 `userToken`。
3. **兜底层全部未接入**：T0（WorkBuddy）、T1（腾讯/阿里/火山）、T3（DeepSeek 官方 API）均未配置，目前无降级能力。
4. **DSH 未切换且配置方式待统一**：DSH 尚未指向 `http://127.0.0.1:33101/v1`；且需明确后续是通过 `cc-switch` 还是直接编辑 `~/.dsh/profiles/web/cordis.patch.yml` 管理，避免互相覆盖。

## 5. 已知问题与架构限制

- **首字延迟高**：DeepSeek 网页版经 OpenSeek 首字约 `20–38s`，客户端日志曾出现 15s 左右主动取消（`client_gone`）。
- **OpenSeek 能力受限**：单账号、不支持图片、思考为全局开关（`thinking_enabled`）、不校验客户端 key。
- **可见性边界**：`new-api` 仅到渠道级，看不到 sidecar 内部账号池与额度。
- **跨机器初始化仍需手工**：`bootstrap.ps1` 只准备文件与容器，new-api 管理员、渠道、令牌与 DSH 配置仍需手动完成。
- **Magpie 不接管主链路**：因每 30 秒重写 DSH 配置会与手改/cc-switch 冲突，已推迟至二期独立 profile A/B（详见 [magpie.md](magpie.md)）。

## 6. 下一步

详细阶段清单与验收标准见 [roadmap.md](roadmap.md)（从「阶段 0：准备」开始）。
