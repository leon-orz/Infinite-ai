# PowerShell 运维脚本

执行顺序及验收见[部署与迁移](../../docs/deploy.md)和 [WorkBuddy 接入](../../docs/workbuddy-t0.md)。以下仅说明脚本的实际用途与当前限制。

| 脚本 | 用途 |
|---|---|
| [bootstrap.ps1](bootstrap.ps1) | 准备配置和 OpenSeek 源码；默认启动服务，`-NoStart` 只准备文件；可用 `-OpenSeekZip` 提供本地源码包 |
| [start-stack.ps1](start-stack.ps1) | 启动基础服务；WorkBuddy 请用独立启动脚本，当前 `-WithWorkBuddy` 的 Compose 参数位置有误 |
| [set-token-from-clipboard.ps1](set-token-from-clipboard.ps1) | 从剪贴板写入 OpenSeek 网页会话令牌 |
| [restart-openseek.ps1](restart-openseek.ps1) | 重建 OpenSeek 容器；`-NoBuild` 跳过镜像构建 |
| [init-workbuddy.ps1](init-workbuddy.ps1) | 初始化 T0 文件；无参数会保留配置并同步测试 Key，`-Force` 会覆写配置 |
| [restart-workbuddy.ps1](restart-workbuddy.ps1) | 启动 T0；已有容器不保证重新创建，当前编排也不支持 `-Build` 从源码构建 |
| [save-client-key.ps1](save-client-key.ps1) | 从剪贴板更新网关令牌本地副本 |
| [save-workbuddy-key.ps1](save-workbuddy-key.ps1) | 从剪贴板更新 T0 API Key 本地副本；脚本初始化时已写入同一文件 |
| [test-gateway.ps1](test-gateway.ps1) | 经网关测试，建议显式指定 `-Model`；`-GatewayUrl` 填宿主基址，不加 `/v1` |
| [test-workbuddy.ps1](test-workbuddy.ps1) | 直连测试 T0，`-PanelUrl` 填宿主基址，不加 `/v1` |
| [test-t1-providers.ps1](test-t1-providers.ps1) | 探测云厂商的实际聊天端点、模型及工具调用 |
| [configure-newapi.ps1](configure-newapi.ps1) | 实验性管理员、渠道与令牌自动化；首次部署优先走面板 |

测试脚本会发真实请求，可能消耗额度。`-Stream` 和 `-TestTools` 分开跑：退出码或首帧成功不能替代对非流式 `tool_calls` 的人工确认。[`_common.ps1`](_common.ps1) 是共用函数库，不单独执行。

## 渠道配置自动化的限制

- `-WorkBuddy` 目前使用占位 Key，不能用于启用了 `api_key` 的 T0。按 [WorkBuddy 接入](../../docs/workbuddy-t0.md)手工填真实渠道 Key。
- `-WhatIf` 仍访问网关并读取管理员密码；当前渠道预览分支可能读取未初始化的渠道索引，不能当作离线检查。
- 渠道按名称更新，但 `-CreateToken` 会尝试新建令牌，并可能覆盖本地令牌副本。脚本请求创建的令牌默认无有效期和额度上限；`-Group` 设置的是渠道分组。已有令牌时不要把此开关留在例行更新命令中。

## T1 云厂商

用自己的厂商 Key（例如 `TENCENT_HUNYUAN_KEY`、`DASHSCOPE_API_KEY` 或 `ARK_API_KEY`），逐家验证。示例：

```powershell
.\stack\scripts\test-t1-providers.ps1 -Provider dashscope -Models -Tools
```

`-Provider` 支持 `hunyuan`、`dashscope`、`ark`；`-BaseUrl` 和 `-Model` 可覆盖脚本预设。直连结果只说明本次请求的厂商端点，不能直接证明脚本给出的 `base_url` 建议能用于 `new-api`。接入后仍要实际测试网关的 URL 拼接、渠道、分组和模型映射。
