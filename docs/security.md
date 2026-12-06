# 安全与凭据

Compose 只把服务发布到宿主机 IPv4 回环，见[服务地址表](architecture.md#服务地址)。不要把网关、sidecar API 或管理面板绑定到所有宿主网卡；特别是 OpenSeek 直连不依赖客户端令牌，不能把本地调试口当公共入口。WorkBuddy 容器内部监听与宿主机发布地址是两回事，不能用改宿主绑定来修复容器网络。

## 哪些不能提交

| 位置 | 敏感内容 |
|---|---|
| `stack/.env` | 网关 `SESSION_SECRET` |
| `stack/client-key.txt`、`stack/workbuddy-key.txt` | 客户端令牌、WorkBuddy API Key 的本地副本 |
| `data/new-api/` | 网关持久化数据，可能含渠道密钥、令牌和日志 |
| `data/workbuddy/` | 明文 `api_key`、OAuth 凭据、状态与日志 |
| `.sidecars/openseek/.env` | DeepSeek 网页会话令牌 |

[`.gitignore`](../.gitignore) 已排除这些路径，但不会保护已跟踪文件，也不覆盖另起名字的导出文件。日志、截图和备份按敏感数据处理；分享前去掉凭据、账号及请求正文。模型请求可能发送到外部服务，不要在提示中放生产密钥或无权发送的数据。

## 备份与轮换

- 停止相关容器再做一致性备份。备份 `stack/.env` 与 `data/new-api/`；启用 T0 时备份整个 `data/workbuddy/`；启用 T2 时备份 `.sidecars/openseek/.env` 和自定义 `config.json`（如有）。同时记录镜像和源码版本。备份加密保存，不经 Git 或聊天工具传递。恢复顺序见[迁移说明](deploy.md#迁移现有实例)。
- **客户端令牌**：在网关面板创建替代令牌，更新本地副本和客户端；确认可用后撤销旧令牌。若已泄露，先撤销旧令牌再恢复客户端。
- **OpenSeek 网页会话**：刷新会话并按[部署步骤](deploy.md#首次部署)重建；云厂商和官方 API Key 从各自控制台轮换，并同步更新网关渠道。
- **WorkBuddy Key**：先备份，在现有 `data/workbuddy/config.json` 中只修改 `api_key`，不用会重置其他字段的 `-Force`；无参数运行 `init-workbuddy.ps1` 同步本地副本。从仓库根目录执行 `docker compose --env-file stack/.env -f stack/docker-compose.yml --profile workbuddy up -d --force-recreate workbuddy`，再更新网关的 T0 渠道 Key，并按[直连和网关步骤](workbuddy-t0.md)复测。

## 第三方与泄露处置

如需升级，优先使用已审查并记录的版本，先备份再验证。不要把 `.env` 或凭据复制到 OpenSeek 构建上下文中的普通文件；[镜像排除规则](../stack/openseek/Dockerfile.dockerignore)不是任意文件的脱敏工具。

怀疑泄露时，先停止相关流量并撤销或轮换凭据，再查明调用范围。若进入 Git 历史，轮换后再安排清理历史；只删当前文件不能使旧凭据失效。
