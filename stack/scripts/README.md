# 运维脚本

所有脚本均为 PowerShell，放在 `stack/scripts/`，通过 `$PSScriptRoot` 定位路径，不依赖当前目录。
共用函数在 [`_common.ps1`](_common.ps1)（HTTP 封装、`.env` 读写、无 BOM 写文件、SSE 首字计时），各脚本用点源加载。

## 1. 脚本索引

| 脚本 | 作用 | 会改什么 |
|---|---|---|
| `_common.ps1` | 共用函数库（不单独执行） | 无 |
| `bootstrap.ps1` | 新机器一键准备：env、OpenSeek 源码、启动 | 本机配置 + Docker |
| `start-stack.ps1` | 启动/更新运行栈（`-WithWorkBuddy` 一并拉起 T0） | Docker 容器 |
| `restart-openseek.ps1` | 改 OpenSeek token/config 后重建 | openseek 容器 |
| `set-token-from-clipboard.ps1` | 从剪贴板写 `.sidecars/openseek/.env` | 本机 sidecar 配置 |
| `init-workbuddy.ps1` | 生成 T0 `config.json` + 随机 api_key + 数据目录 | 本机 T0 配置 |
| `restart-workbuddy.ps1` | 启动/重建 T0 WorkBuddy 容器 | workbuddy 容器 |
| `save-client-key.ps1` | 从剪贴板写 `stack/client-key.txt` | 本机 new-api 令牌文件 |
| `save-workbuddy-key.ps1` | 从剪贴板写 `stack/workbuddy-key.txt` | 本机 T0 API Key 文件 |
| `test-gateway.ps1` | 经 new-api 验证（模型/流式/工具） | 只读（发真实请求） |
| `test-workbuddy.ps1` | 直连 T0 面板自检 | 只读（发真实请求） |
| `test-t1-providers.ps1` | 直连验证 T1 三家云厂商 | 只读（发真实请求） |
| `configure-newapi.ps1` | 建 T0/T1/T2 渠道 + 客户端令牌 | new-api 服务端配置 |

## 2. 常用用法

```powershell
# 新机器首次准备（推荐）
.\stack\scripts\bootstrap.ps1

# 已复制 DeepSeek userToken
.\stack\scripts\bootstrap.ps1 -DeepSeekTokenFromClipboard

# 只准备文件，不启动
.\stack\scripts\bootstrap.ps1 -NoStart

# 启动运行栈（含 T0）
.\stack\scripts\start-stack.ps1 -WithWorkBuddy

# 填 DeepSeek token（先复制 userToken 到剪贴板）
.\stack\scripts\set-token-from-clipboard.ps1
.\stack\scripts\restart-openseek.ps1

# T0：初始化 → 启动 → 存 API Key → 自检
.\stack\scripts\init-workbuddy.ps1
.\stack\scripts\restart-workbuddy.ps1
.\stack\scripts\save-workbuddy-key.ps1
.\stack\scripts\test-workbuddy.ps1 -TestTools

# 建渠道与令牌（-WhatIf 先预览）
.\stack\scripts\configure-newapi.ps1 -OpenSeek -WorkBuddy -CreateToken -WhatIf
.\stack\scripts\configure-newapi.ps1 -OpenSeek -WorkBuddy -CreateToken

# 填 new-api 令牌（先复制 key 到剪贴板）
.\stack\scripts\save-client-key.ps1

# 验证
.\stack\scripts\test-gateway.ps1 -Model auto -TestTools
.\stack\scripts\test-t1-providers.ps1 -All -Tools -Models
```

## 3. 参数说明

### bootstrap.ps1

| 参数 | 作用 |
|---|---|
| `-DeepSeekTokenFromClipboard` | 从剪贴板写入 DeepSeek `userToken` |
| `-OpenSeekRepo <url>` | 替换 OpenSeek 源码地址（默认官方仓库，可指向镜像） |
| `-OpenSeekZip <zip>` | 不从 GitHub clone，改用本地 zip |
| `-NoStart` | 只准备文件，不检查 Docker、不启动服务 |

不配置 new-api 管理员/渠道/客户端令牌，也不改 DSH。

### start-stack.ps1

| 参数 | 作用 |
|---|---|
| `-WithWorkBuddy` | 追加 `--profile workbuddy`，一并启动 T0 |
| `-WhatIf` | 只打印命令，不执行 |

### configure-newapi.ps1

| 参数 | 作用 |
|---|---|
| `-SetupAdmin` | 系统未初始化时创建首个管理员（用户名 ≤12 字符） |
| `-AdminUser <name>` | 管理员用户名，默认 `admin` |
| `-AdminPassEnv <var>` | 从该环境变量读密码，默认 `NEWAPI_ADMIN_PASSWORD`；未设置则交互输入 |
| `-OpenSeek` / `-WorkBuddy` / `-T1` | 分别建立 T2 / T0 / T1 渠道 |
| `-CreateToken` | 建客户端令牌并把明文写入 `stack/client-key.txt` |
| `-TokenName <name>` | 令牌名，默认 `dsh` |
| `-Group <name>` | 渠道分组，默认 `default` |
| `-WhatIf` | 只预览，不写服务端 |

幂等：按渠道名匹配，已存在则 `PUT` 更新，不存在则 `POST` 新建。

### test-gateway.ps1

| 参数 | 作用 |
|---|---|
| `-Model <name>` | 模型名，默认 `deepseek-chat`；阶段 1 起用 `auto` |
| `-Stream` | 测 SSE 流式与真·首字延迟 |
| `-TestTools` | 发带 `tools` 的请求验证 `tool_calls` |
| `-AllModels` | 依次测 `auto` / `chat` / `deepseek-chat` |
| `-GatewayUrl <url>` / `-KeyFile <path>` | 覆盖默认地址与令牌文件 |

### test-workbuddy.ps1

| 参数 | 作用 |
|---|---|
| `-Model <name>` | 指定模型；不传则从 `/v1/models` 自动挑 `cn:` 对话模型 |
| `-TestTools` / `-Stream` | 额外验证工具调用 / 流式首字 |
| `-PanelUrl <url>` / `-KeyFile <path>` | 覆盖默认地址与 API Key 文件 |

### test-t1-providers.ps1

| 参数 | 作用 |
|---|---|
| `-All` | 三家全测（缺 Key 时交互提示从剪贴板读取） |
| `-Provider hunyuan\|dashscope\|ark` | 只测指定厂商 |
| `-Models` / `-Tools` / `-Stream` | 追加 `/models` / `tool_calls` / 首字延迟验证 |
| `-BaseUrl` / `-Model` | 覆盖默认地址与模型 |

每家会依次探测 `root + /v1/chat/completions` 与 `root + /chat/completions` 两种拼法，
并直接给出该填进 `new-api` 渠道的 `base_url`。

## 4. 约定

- 不在终端输出 token / key / 密码；只提示写入路径。
- `test-*.ps1` 会发真实请求，可能消耗上游额度。
- 写 `.env` / `config.json` 一律用 `Write-Utf8NoBom`，避免 Windows PowerShell 5.1 的 UTF-8 BOM 污染首个键。
- 脚本失败时直接抛错或 `Exit-WithMessage`，不吞异常。
- 新增脚本要更新本文件与 [docs/README.md](../../docs/README.md)。