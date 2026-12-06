# WorkBuddy 接入（T0，待联调）

仓库已配置可选的 `workbuddy` 容器；当前没有 OAuth、工具调用和经网关转发的联调通过记录。以下为验收流程，不是可用性承诺。仅以一个本人获授权的账号、小流量测试；遇到上游账号限制时停止请求并查明原因。

## 1. 初始化与登录

先按[部署指南](deploy.md)准备基础栈并初始化 `new-api`，然后从仓库根目录运行：

```powershell
.\stack\scripts\init-workbuddy.ps1
.\stack\scripts\restart-workbuddy.ps1
```

初始化生成 `data/workbuddy/config.json` 和随机 `api_key`，并写一份到 `stack/workbuddy-key.txt` 供直连测试。普通重跑保留现有配置；不要为了同步 Key 而加 `-Force`。Compose 要求 `config.json` 在启动前是文件，OAuth 凭据与运行数据也保存在 `data/workbuddy/`。

打开 [WorkBuddy 本地面板](http://127.0.0.1:33863/panel/)，通过「添加账号」完成 OAuth。尚无可用账号时 `/healthz` 可能回 503，容器仍可能已经启动；先看面板是否可达，再排查账号状态。

## 2. 直连验证

```powershell
.\stack\scripts\test-workbuddy.ps1
.\stack\scripts\test-workbuddy.ps1 -TestTools
```

验收时确认 `/healthz` 为 200 且有至少一个健康账号、`/v1/models` 返回可用模型、对话结果有效，并且非流式工具测试明确打印工具名。仅有 HTTP 200 或脚本退出成功都不够。若需记录流式性能，另用 `-Stream`；首帧到达不等于结构化工具调用成功。测试可能消耗上游额度。

## 3. 在 new-api 手工接入

在 `new-api` 面板添加 OpenAI 兼容渠道：

- **代理地址**：`http://workbuddy:7863`，不加 `/v1`，不用宿主机面板地址。
- **渠道 Key**：填 WorkBuddy 自身的 `api_key`，必须与 `data/workbuddy/config.json` 一致；不填 `sk-dummy`，也不填 `new-api` 的客户端令牌。现有 `configure-newapi.ps1 -WorkBuddy` 硬编码占位密钥，本流程不使用它。
- **模型**：从直连验证的模型列表挑一个已实测的模型，保留返回的前缀（如 `cn:`）；加入客户端模型别名 `auto` 并映射到该模型。
- **分组与优先级**：与用于测试的客户端令牌及其他参与回落的渠道匹配；T0 优先级用 `100`。

先跑面板的渠道测试，再用 `test-gateway.ps1 -Model auto -TestTools` 检查 `tool_calls`，并在网关日志确认该次请求命中 T0，而不是落到了其他渠道。

## 排查与回退

| 现象 | 操作 |
|---|---|
| 容器启动失败 | 先确认本地 `config.json` 是文件，再检查 `docker logs workbuddy`；不要用覆盖配置或提高容器权限来掩盖原因 |
| 直连 401 | 核对本地自检 Key 与 `api_key`；只需同步时无参数重跑初始化脚本 |
| 直连可用，网关 401 或连接失败 | 检查渠道 Key 与容器内地址；轮换后须更新渠道 Key |
| 503 或模型列表为空 | 查账号授权、额度和冷却；容器在线不代表有可用模型 |
| T0 影响主链路 | 先在网关面板停用 T0 渠道，再验证其他已接入渠道；保留 T0 数据供排查 |

升级前记录现用镜像版本并备份 `data/workbuddy/`。默认编排使用 `latest`，不保证两次拉取相同；不要在不知原版本时承诺能回滚。密钥轮换见[安全与凭据](security.md#备份与轮换)。
