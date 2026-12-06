# Magpie 评估

> 状态：**选型评估文档（二期备选），未安装、未替换 `new-api`。** 2026-12-04 研读源码后结论：**不接管主链路**，二期用独立 profile 做 A/B（详见 [roadmap.md](roadmap.md)）。

## 1. 它是什么

[Magpie](https://usemagpie.ai/zh/) 是一个本地 AI 网关 + Agent 配置器，默认跑在 `127.0.0.1:3425`，MIT 开源，支持 Windows/macOS/Linux。

核心能力：

- 供应商/订阅/API Key 统一管理，多个账号/Key 轮询。
- OpenAI Chat、OpenAI Responses、Anthropic Messages、Gemini 协议互转，支持流式、工具调用、推理。
- 给 Claude Code、Codex、OpenCode、Pi、DeepSeek Harness 等 Agent 自动改写配置。
- 路由组、优先级、权重、轮流、用量优先、重置前用完、免费优先、会话保持。
- 额度/重置时间/429 冷却/故障转移/用量统计。
- 本地脱敏：请求离开电脑前替换 key/token。

参考：

- 首页：[usemagpie.ai](https://usemagpie.ai/zh/)
- 快速上手：[快速上手文档](https://usemagpie.ai/docs/zh/start)
- 路由组：[路由组文档](https://usemagpie.ai/docs/zh/routing-groups)
- GitHub：[yetone/magpie](https://github.com/yetone/magpie)

## 2. 对我们有用的点

- **自定义 OpenAI 兼容地址**：可以把 OpenSeek、WorkBuddy2API、Trae2API 都作为 provider 接进去。
- **更接近“号池可见”**：账号/Key、额度、重置时间、冷却、用量统计都在一个 UI。
- **Agent 配置自动化**：DSH 可以不用手动改 base URL/model。
- **路由组**：可以把 T0 sidecar、T1 免费、T2 官方付费组成 `group/deepseek`，按顺序/额度/免费优先路由。
- **本地脱敏**：对把代码发给第三方反代有一定价值（但不是隐私保证）。

## 3. 不适合/要注意

- **不是反代工具**：WorkBuddy/Trae/网页 chat 仍需要 sidecar；Magpie 只聚合它们。
- **号池边界**：sidecar 内部的账号池/面板仍由 sidecar 提供；Magpie 看到的是 provider 级。
- **和 cc-switch 冲突**：两者都可能改 DSH 配置；同时用要小心，最好选一个配置管理器。
- **配置写权**：magpie 运行时会每 30 秒重写 DSH 的 `cordis.patch.yml` 路由（`KeepDshWired`），手改/cc-switch 会被覆盖。
- **协议/能力差异**：自定义 provider 的工具调用、图片、思考能力取决于 sidecar，不取决于 Magpie。
- **额度感知的边界**：它能读原生订阅（Claude/ChatGPT 等）的额度；对自定义 OpenAI provider 读不到，只能靠上游错误码触发回退。

## 4. 和 new-api 的对比

| 维度 | new-api（当前） | Magpie（候选） |
|---|---|---|
| 定位 | 通用聚合网关 | 本地网关 + Agent 配置器 |
| 号池/额度 UI | 渠道级 | 更接近账号/Key 级 |
| 路由组 | 渠道优先级/权重 | 路由组/规则/免费优先/会话保持 |
| Agent 配置 | 手动 | 自动改写 |
| 协议转换 | 有 | 有 |
| 脱敏 | 无 | 有 |
| 成熟度 | 高 | 新 |
| 当前状态 | 已跑通 | 未安装 |

## 5. 实现原理（2026-12-04 源码研读）

### 5.1 意图路由

一轮对话开始时，由路由组指定的一个小模型（`Group.Classifier`）判断用户消息属于哪一类，规则据此把该成员排在前面。核心文件：`internal/gateway/classify.go`、`internal/gateway/rules.go`、`internal/provider/grouprule.go`。

要点：

- **规则结构**：`Rule{Use, More, UseEffort, Tokens, Images, Effort, Agents, Intent, Compact, Time, Folders, Where, Pause}`；`Intent` 只是众多条件之一，其余条件（长度、带图、agent、时段、文件夹）不需要模型判断。
- **只问必要的问题**：先用静态条件预筛，只有“只差 intent 就能匹配”的规则才把 intent 送去分类（`provider.Intents(g.Rules, q)`）。
- **分类请求**：编号选项 + `temperature: 0` + 关闭推理 + `max_tokens: 2048`；只回数字，0 表示都不匹配（`readIntent`）。
- **上下文**：分类器会被告知上一轮的 intent、上一条用户消息、助手最后回复、会话首个任务、最近工具结果、图片数量；承接性短句（继续、改这个）沿用上一轮。
- **失败处理**：相同问题 10 分钟缓存；并发同问题合并；分类器失败 30 秒内不再问；失败时继承上一轮 intent；可配多个分类器依次降级。
- **turn 内不换模型**：工具调用结果回到本轮开始时选定的成员；只有上下文超出模型窗口时才重新看规则。
- **启发式**：用户说“还是不行/没成功”时强制归到 hard 类（`redoKind`）。
- **成本优化**：还会比较“换模型省的钱”与“丢掉上游 prompt cache 的代价”，必要时留在原模型（`Stay`/`Step`/`Down`）。

### 5.2 账号池与故障转移

- 候选顺序：一个 provider 的每个 key/账号 → 它的 `Fallback` 模型 → 全局 fallback；冷却中的排最后。
- 尝试循环：按路由策略（smart/order/rotate/usage/pace/weight/free/fast/drain…）排序后逐个 try；**只要失败发生在回复内容发出之前**，就换下一个候选。
- “答不了”的判断：429/额度/401/5xx/超时/连接中断；失败触发冷却（rest），429 但仍有额度的账号“沉底”（sink）。
- 对话粘性（affinity）：对话尽量固定在回答过它的 key/账号上，保住上游 prompt cache；只有失败/额度/手动才迁走。
- 限流：每账号并发、排队、RPM；`MaxAccounts`、`MaxSessions`。
- 可观测：每次决策写 trace（候选、冷却、哪个 try 回答、分类器说了什么）。

## 6. 建议实验（二期，独立环境）

1. 用**独立 DSH profile 或独立 `DSH_HOME`** 安装 Magpie，不碰 `web` 主 profile。
2. 添加自定义 OpenAI 兼容 provider（先接 OpenSeek 或 new-api）。
3. 建 `order` 路由组，验证“第一个用完切下一个”。
4. 验证 WorkBuddy 社区插件能否稳定提供工具调用。
5. 对比：首字延迟、工具调用、故障转移、配置冲突、额度可见性。

## 7. 结论

**有用，但现阶段不接管主链路。** 它解决的是“配置聚合 + 路由组 + 脱敏”，而当前团队最缺的是“把免费额度按层串起来”——这件事 new-api 的渠道优先级/重试已经能做，改动更小。二期用独立 profile 验证后再决定是否迁移。
