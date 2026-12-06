# T0：WorkBuddy / CodeBuddy 接入（完整开发流程）

> 状态：**代码与配置已就绪，尚未联调**（开发机无 Docker）。所有步骤标注为「待联调验证」的部分，
> 需在装有 Docker Desktop 的机器上按顺序执行并记录结果。
> 相关：[sidecars.md](sidecars.md) · [roadmap.md](roadmap.md) · [architecture.md](architecture.md) · [security.md](security.md)

## 1. 目标与定位

把腾讯 WorkBuddy / CodeBuddy 账号池包装成 **T0 层**（优先级最高）的 OpenAI 兼容上游，由 `new-api` 统一对外暴露为 `auto` 模型，从而与 T1（云厂商）/ T2（OpenSeek）/ T3（官方 API）形成四层兜底。

选型：`misakano7545/workbuddy2api-panel`（本仓调研结论的首选，见 [sidecars.md](sidecars.md)）。

## 2. 组件与端口

| 组件 | 宿主地址 | 容器内 | 说明 |
|---|---|---|---|
| `workbuddy`（T0 面板 + 网关） | `http://127.0.0.1:33863` | `7863` | OpenAI 兼容 API + Web 面板 + `/mcp` |
| `new-api`（统一入口） | `http://127.0.0.1:33101` | `3000` | T0 渠道代理地址填 `http://workbuddy:7863` |

**容器网络**：`workbuddy` 与 `new-api` 在同一 compose 网络，`new-api` 渠道必须用服务名 `http://workbuddy:7863`；**禁止填 `127.0.0.1:33863`**（容器内会指向 `new-api` 自身）。

## 3. 文件布局

```text
stack/
├─ docker-compose.yml                    # workbuddy 服务（profile: workbuddy）
├─ workbuddy/
│  ├─ README.md                          # 目录说明
│  └─ config.example.json                # 配置模板（不含真实 api_key）
└─ scripts/
   ├─ init-workbuddy.ps1                 # 生成 data/workbuddy/config.json + 随机 api_key
   ├─ restart-workbuddy.ps1              # 启动/重建 workbuddy 容器
   ├─ save-workbuddy-key.ps1             # 剪贴板保存 API Key → stack/workbuddy-key.txt
   ├─ test-workbuddy.ps1                 # 面板自检（healthz/模型/对话/工具/流式）
   └─ configure-newapi.ps1               # 建 T0/T2/T1 渠道 + 客户端令牌

data/workbuddy/                          # gitignore，运行时生成
├─ config.json                           # → /app/config.json
├─ auths/                                # → /app/auths（OAuth 凭证）
└─ data/                                 # → /app/data（state/日志/余额历史）
```

## 4. 首次部署流程

### 4.1 准备配置（可在无 Docker 的机器上先做）

```powershell
.\stack\scripts\init-workbuddy.ps1
```

产物：

- `data/workbuddy/config.json`：由 `stack/workbuddy/config.example.json` 复制，并注入 48 位随机 `api_key`。
- `stack/workbuddy-key.txt`：与上面 `api_key` 相同的明文，供测试脚本使用（**不要提交**）。
- `data/workbuddy/auths/`、`data/workbuddy/data/`：目录预建，避免 Docker 把挂载点建成文件/目录不匹配。

> 注意：容器内以 uid `10001` 运行。若 Windows/WSL 下挂载目录出现 `permission denied`，
> 有两种解法：给 compose 的 `workbuddy` 服务加 `user: "0:0"`（省事，隔离性差），
> 或改用 Linux/绑定目录属主为 10001。首轮联调建议先按默认跑，遇到写失败再调。

### 4.2 启动容器

```powershell
.\stack\scripts\restart-workbuddy.ps1
```

等 `/healthz` 通过（脚本内置 90 秒轮询）。此时账号池为空，属正常。

### 4.3 添加账号（唯一需要人工浏览器的步骤）

1. 打开 `http://127.0.0.1:33863/panel/`。
2. 点「添加账号」→「浏览器登录」→「获取授权链接」。
3. 在任意浏览器（含手机）打开该链接，登录**一个** WorkBuddy/CodeBuddy 账号。
4. 回到面板等待完成；服务端会落盘 `data/workbuddy/auths/workbuddy-<uid>.json` 并热加载进池。

站点选择（账户所属区域）：

| 站点 | 说明 |
|---|---|
| `cn` | 国内版，`copilot.tencent.com`（默认） |
| `intl` | 官方国际站 `www.codebuddy.ai` |
| `workbuddy` | 旧桌面端国际版 `www.workbuddy.ai` |

> **风控红线**：国内 `x-device-token` 一设备一账号，**严格只加 1 个号**。多号会被平台关联，
> 详细边界见 [security.md](security.md) 第 3 节。

### 4.4 自检 T0

```powershell
# 健康 + 模型列表 + 一次对话
.\stack\scripts\test-workbuddy.ps1

# 追加工具调用验证（DSH 编码场景必需）
.\stack\scripts\test-workbuddy.ps1 -TestTools

# 测流式首字延迟
.\stack\scripts\test-workbuddy.ps1 -Stream
```

通过标准：`/healthz` 返回 200 且 `healthy >= 1`；`/v1/models` 非空；对话返回 200；
`-TestTools` 时响应体含 `tool_calls`。

### 4.5 接入 new-api

```powershell
# 只建 T0 渠道 + 建客户端令牌（T2 也一起建则加 -OpenSeek）
.\stack\scripts\configure-newapi.ps1 -WorkBuddy -CreateToken
```

脚本的行为：

| 动作 | 接口 |
|---|---|
| 检测初始化状态 | `GET /api/setup` |
| 登录取 JWT | `POST /api/user/login` → `data.access_token`（15 分钟有效） |
| 建/改 T0 渠道 | `POST /api/channel/`（新建）或 `PUT /api/channel/`（同名更新） |
| 测试渠道 | `GET /api/channel/test/{id}?model=cn:deepseek-v4.1-flash` |
| 建令牌 + 取明文 | `POST /api/token/` → `GET /api/token/` 定位 id → `POST /api/token/{id}/key` |

T0 渠道参数（脚本已内置）：

```text
type        = 1（OpenAI 兼容）
name        = WorkBuddy T0
base_url    = http://workbuddy:7863   （不带 /v1）
key         = sk-dummy                （WorkBuddy 不校验上游 key，由它自己的 api_key 管鉴权）
models      = auto,chat,cn:deepseek-v4.1-flash,cn:glm-5.3-flash
group       = default
priority    = 100                     （高于 T1=60、T2=20）
model_mapping = {"auto":"cn:deepseek-v4.1-flash","chat":"cn:deepseek-v4.1-flash"}
```

### 4.6 端到端验收

```powershell
# 经 new-api 走 auto，验证工具调用
.\stack\scripts\test-gateway.ps1 -Model auto -TestTools
```

通过后再把 DSH 的 `baseURL` 切到 `http://127.0.0.1:33101/v1`、模型填 `auto`。

## 5. 关键参数说明

### 5.1 模型名与域前缀

WorkBuddy 的模型名带 `cn:` / `global:` 前缀，这是**网关侧选号协议**，出站前被剥掉：

- 不带前缀 = 固定走 `cn` 域（默认）。
- `/v1/models` 返回的条目**全部带前缀，没有裸名**。
- 两个域模型目录、免费额度、积分各自独立，同名模型价格常不同。

因此 `new-api` 侧用 `model_mapping` 把统一名映射到带前缀的真实名（脚本已配好）。

### 5.2 必要环境变量（compose 已内置）

| 变量 | 值 | 为何必需 |
|---|---|---|
| `WB2A_LISTEN` | `127.0.0.1:7863` | 程序缺省只绑回环，容器内必须放开，否则端口映射进来的连接全被拒 |
| `WB2A_NO_BROWSER` | `1` | 容器内无浏览器，避免启动时尝试打开面板 |
| `TZ` | `Asia/Shanghai` | 定时任务（签到/保活/成长任务）按本地时间执行 |

### 5.3 健康检查

- `GET /healthz`（**无鉴权**）：200 = 有可服务账号；503 = 池满/全部冷却/无号。
  响应含 `healthy` / `total` / `realm_servable` / `reauth_required` / `zero_credit` 等。
- `GET /status`：需 Bearer，返回完整池详情。

> `/v1/models` 是纯动态、无静态兜底的：**空列表通常表示无可用账号，不等于网关宕机**。
> 探活一律走 `/healthz`。

## 6. 配置要点（`data/workbuddy/config.json`）

模板已按上游默认值收敛，联调时最可能需要调整的项：

| 配置项 | 默认 | 说明 |
|---|---|---|
| `api_key` | 随机生成 | 客户端鉴权用；**为空表示不鉴权**（切勿留空） |
| `pool.max_in_flight` / `max_in_flight_global` | 3 / 2 | 单号在途并发上限；单号场景调高会更容易 `429 pool_busy` |
| `pool.reserve_credits` | 10 | 余额低于此值停止接单，避免被用到 0 触发上游提醒 |
| `pool.selection_strategy` | `weighted` | 单号场景影响不大；多号再考虑 `order` / `rotate` |
| `schedule.*` | 签到 9/21、活跃 10、保活 22、成长任务 11 | 定时任务，单号也会跑，注意积分消耗 |
| `models.hidden` / `models.allowed` | 空 | 需要隐藏高价模型时填 |
| `thinking.enabled` / `default_effort` | true / high | 思考档位策略，会改写客户端请求 |
| `features.*` | 全关 | 出图/视频/3D/TTS/ASR/embeddings 默认关闭，DSH 编码场景用不上 |

## 7. 排错表

| 现象 | 原因与处理 |
|---|---|
| 容器启动秒退，日志 `config ... 是目录而非文件` | `data/workbuddy/config.json` 不存在被 Docker 建成目录；删掉该目录后跑 `init-workbuddy.ps1` |
| 端口映射成功但连不上 | 缺 `WB2A_LISTEN=127.0.0.1:7863`（默认只绑回环） |
| `permission denied` 写 `auths/*.json.tmp` | 挂载目录属主不是 uid 10001；加 `user: "0:0"` 或调整属主 |
| `401 invalid_api_key` | `stack/workbuddy-key.txt` 与 `config.json` 的 `api_key` 不一致，重跑 `init-workbuddy.ps1 -Force` |
| `503 no_healthy_account` | 没登录成功 / 积分耗尽 / 全部冷却；看面板账号行状态 |
| `/v1/models` 空 | 无可用账号，或上游目录未拉到（非故障） |
| `429 pool_busy` | 单号在途占满；降并发或等冷却 |
| `400 model_not_allowed` | 模型被 `models.hidden` 或模型规则挡住 |
| `11140` / 账号被限制 | 触发上游风控；**立即停手**，不要换号重试，等冷却 |
| `new-api` 渠道测试 `connection refused` | 用了 `127.0.0.1:33863` 而非 `http://workbuddy:7863`，或两容器不在同一网络 |
| `new-api` 渠道测试 404 | `base_url` 多写了 `/v1`（`new-api` 自己拼 `/v1/chat/completions`） |

## 8. 待联调验证清单

以下项目因开发机无 Docker，均**未验证**，需在目标机器逐项确认并回填结论：

- [ ] `docker compose --profile workbuddy up -d` 能拉取 `ghcr.io/misakano7545/workbuddy2api-panel:latest` 并启动。
- [ ] `data/workbuddy/config.json` 挂载为文件成功，面板可写回（配置页保存不报错）。
- [ ] `/healthz` 返回 200 且 `service=workbuddy2api`。
- [ ] 面板「添加账号」OAuth 流程可完成，凭证落盘 `data/workbuddy/auths/`。
- [ ] `test-workbuddy.ps1` 三项通过（healthz / models / chat）。
- [ ] `test-workbuddy.ps1 -TestTools` 返回 `tool_calls`。
- [ ] `configure-newapi.ps1 -WorkBuddy -CreateToken` 能建渠道、测试通过、导出令牌。
- [ ] `test-gateway.ps1 -Model auto -TestTools` 经 new-api 返回 `tool_calls`。
- [ ] 禁用 T0 渠道后，请求能落到 T1/T2（阶段 3 验证）。
- [ ] 记录 T0 实际首字延迟与成功率，与 T2（OpenSeek 20–38s）对比。

## 9. 安全边界

- 只监听 `127.0.0.1`，端口 `33863` 不暴露局域网/公网。
- `data/workbuddy/` 整目录（含 OAuth 凭证、state、日志）在 `.gitignore` 内，**绝不提交**。
- 面板 API Key 明文存在 `config.json`（上游设计如此），迁移时按密钥对待。
- 严格单号；`x-device-token` 不复用、不与他人共享。
- 该 sidecar 是非官方网关，账号风控风险自担；上游随时可能收紧（详见 [sidecars.md](sidecars.md)）。

## 10. 升级与回滚

升级（上游 `latest` 跟随 main）：

```powershell
docker compose -f stack/docker-compose.yml --profile workbuddy pull workbuddy
.\stack\scripts\restart-workbuddy.ps1
```

升级前备份 `data/workbuddy/config.json` 与 `data/workbuddy/auths/`。
回滚：把 `stack/docker-compose.yml` 中 `image` 改成固定版本标签（如 `:2026.11.1.905`）后重新 `up -d`。