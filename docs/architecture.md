# 架构与渠道

Infinite-ai 在本机提供一个 OpenAI Chat Completions 兼容入口。客户端只访问 `new-api`，由它处理令牌、模型映射和渠道选择。OpenSeek、WorkBuddy 各自管理上游登录与协议转换；云厂商和官方 API 按计划以 HTTPS 直连。网关能看到渠道级状态，不能据此判断 sidecar 内每个账号的额度。

## 服务地址

| 服务 | 宿主机访问 | 同一 Compose 网络内 | 用途 |
|---|---|---|---|
| `new-api` | `http://127.0.0.1:33101` | `http://new-api:3000` | 管理页面；客户端 Base URL 另加 `/v1` |
| `openseek` | `http://127.0.0.1:33266` | `http://openseek:2666` | T2 直连诊断 |
| `workbuddy` | `http://127.0.0.1:33863/panel/` | `http://workbuddy:7863` | T0 面板，需启用 `workbuddy` profile |

宿主端口由 [Compose](../stack/docker-compose.yml) 绑定到 IPv4 回环。容器内的 `127.0.0.1` 指向当前容器，不是宿主机；在 `new-api` 中配置这两个 sidecar 时填表中的容器地址，不加 `/v1`。这是本项目 sidecar 的渠道填法，不应套用于所有云厂商。

## 路由设计

| 层 | 上游 | 优先级 | 仓库中的实现 |
|---|---|---:|---|
| T0 | WorkBuddy / CodeBuddy | 100 | 有可选容器和[独立接入流程](workbuddy-t0.md) |
| T1 | 腾讯混元、阿里百炼、火山方舟 | 60 | 有直连探测和渠道配置脚本；逐家确认实际 URL、模型与网关兼容性 |
| T2 | OpenSeek | 20 | 有镜像定义和[部署流程](deploy.md)，依赖有效的 DeepSeek 网页会话 |
| T3 | DeepSeek 官方 API | 计划最低 | 未纳入渠道自动化；接入前确认计费及回落边界 |

`auto` 和 `chat` 是网关渠道上的模型别名，不是上游模型 ID，也不是能力标签。现有脚本在同一渠道将二者映射到同一个上游模型；手工接入时以渠道模型列表和映射为准。OpenSeek 历史返回 `deepseek-chat` 和 `deepseek-reasoning`，不可把后者写成 `deepseek-reasoner`。

表中是目标顺序，不是已验证的容灾承诺。只有支持所请求模型且实际可用的渠道才能参与路由；重试受网关版本、错误类型等影响，不承诺流中断后续写。协议及工具调用的实测范围见[运行状态](current-state.md)。现阶段不另建网关、不引入其他配置管理器接管主链路，也不做多用户运营或计费。
