# 运行栈手册

本目录只负责**运行**：`new-api` + `openseek`，以及可选的 `workbuddy`（T0）。
架构和跨模块说明见 [`../docs/architecture.md`](../docs/architecture.md)；
T0 完整接入流程见 [`../docs/workbuddy-t0.md`](../docs/workbuddy-t0.md)；
换机器部署见 [`../docs/deploy.md`](../docs/deploy.md)。

## 1. 服务与端口

| 服务 | 容器名 | 宿主地址 | 容器内 | 说明 |
|---|---|---|---|---|
| new-api | `new-api` | `http://127.0.0.1:33101` | `3000` | 统一入口、渠道、令牌、日志、优先级 |
| openseek | `openseek` | `http://127.0.0.1:33266` | `2666` | DeepSeek 网页版 sidecar（T2） |
| workbuddy | `workbuddy` | `http://127.0.0.1:33863` | `7863` | WorkBuddy/CodeBuddy 账号池 + 面板（T0，`profile: workbuddy`） |

- 本项目宿主端口统一使用 `33xxx` 段，避开 `3000`（被 `word-demo-backend` 占用）与 Windows 动态端口段。
- `new-api` 通过容器网络访问 sidecar：`http://openseek:2666`、`http://workbuddy:7863`（**都不带 `/v1`**）。
- 所有端口只绑定 `127.0.0.1`。
- `workbuddy` 默认**不启动**，需显式带 `--profile workbuddy`。

## 2. 首次配置

> 想少手动：先运行 `.\stack\scripts\bootstrap.ps1`。它会生成 `stack/.env`、准备 `.sidecars/openseek`、启动能启动的服务。
> 渠道与令牌可用 `.\stack\scripts\configure-newapi.ps1` 自动创建（`-WhatIf` 可预览）。

### 2.1 new-api 的 session secret

```powershell
Copy-Item stack\.env.example stack\.env
# 编辑 stack\.env，把 SESSION_SECRET 换成随机长字符串（bootstrap.ps1 会自动生成）
```

### 2.2 准备 OpenSeek（T2）

OpenSeek 源码不提交，放在 `.sidecars/openseek`（gitignore）：

```powershell
git clone --depth 1 https://github.com/reth-team/OpenSeek .sidecars/openseek
Copy-Item .sidecars\openseek\.env.example .sidecars\openseek\.env
# 编辑 .sidecars\openseek\.env，把 token= 换成 DeepSeek 网页版 userToken
```

也可以从剪贴板写入：

```powershell
.\stack\scripts\set-token-from-clipboard.ps1
```

> 国内访问 GitHub 慢时，可以先用镜像下载 zip；只要能拿到 OpenSeek 源码即可。
> Dockerfile 由本仓库提供：`stack/openseek/Dockerfile`，不用在 sidecar 里创建。

### 2.3 启动

```powershell
.\stack\scripts\start-stack.ps1                  # new-api + openseek
.\stack\scripts\start-stack.ps1 -WithWorkBuddy   # 同时拉起 T0
```

### 2.4 初始化 new-api

```powershell
# 首次：创建管理员（用户名 ≤12 字符）
.\stack\scripts\configure-newapi.ps1 -SetupAdmin

# 建渠道 + 客户端令牌（幂等，可重复执行）
.\stack\scripts\configure-newapi.ps1 -OpenSeek -WorkBuddy -CreateToken
```

手工方式（面板）也可：打开 `http://127.0.0.1:33101` 创建管理员，然后添加渠道：

| 字段 | T2 OpenSeek | T0 WorkBuddy |
|---|---|---|
| 类型 | OpenAI | OpenAI |
| 代理地址 | `http://openseek:2666` | `http://workbuddy:7863` |
| 密钥 | `sk-dummy` | `sk-dummy` |
| 模型 | `auto,chat,deepseek-chat,deepseek-reasoning` | `auto,chat,cn:deepseek-v4.1-flash` |
| 模型映射 | `{"auto":"deepseek-chat","chat":"deepseek-chat"}` | `{"auto":"cn:deepseek-v4.1-flash","chat":"cn:deepseek-v4.1-flash"}` |
| 优先级 | 20 | 100 |

> **代理地址一定不带 `/v1`**：`new-api` 自己拼 `/v1/chat/completions`。
> 当前 OpenSeek 模型是 `deepseek-chat` / `deepseek-reasoning`，不是 `deepseek-reasoner`。

### 2.5 客户端令牌

优先用 `configure-newapi.ps1 -CreateToken`（自动落盘 `stack/client-key.txt`）；手工则在 new-api → 令牌 → 添加，复制 key 后：

```powershell
.\stack\scripts\save-client-key.ps1
```

客户端配置：

- Base URL：`http://127.0.0.1:33101/v1`
- API Key：new-api 令牌（`stack/client-key.txt`）
- 模型：`auto`（阶段 1 起）/ `deepseek-chat`（旧配置）

DSH 的配置由用户通过 cc-switch 或手改 `~/.dsh/profiles/web/cordis.patch.yml` 管理；本仓库不直接改 `~/.dsh`。

### 2.6 T0 WorkBuddy（可选）

```powershell
.\stack\scripts\init-workbuddy.ps1       # 生成 data/workbuddy/config.json + 随机 api_key
.\stack\scripts\restart-workbuddy.ps1    # 启动容器
# 打开 http://127.0.0.1:33863/panel/ 用「添加账号」完成 OAuth（严格单号）
.\stack\scripts\save-workbuddy-key.ps1   # 从面板复制 API Key 后执行
.\stack\scripts\test-workbuddy.ps1 -TestTools
```

细节见 [`../docs/workbuddy-t0.md`](../docs/workbuddy-t0.md)。

## 3. 脚本

| 脚本 | 作用 |
|---|---|
| `scripts/bootstrap.ps1` | 新机器一键准备：`stack/.env`、OpenSeek 源码、启动 |
| `scripts/start-stack.ps1` | 启动/更新运行栈（`-WithWorkBuddy` 含 T0） |
| `scripts/restart-openseek.ps1` | 改 token/config 后重建 openseek |
| `scripts/set-token-from-clipboard.ps1` | 从剪贴板写 DeepSeek token |
| `scripts/init-workbuddy.ps1` | 生成 T0 配置与随机 api_key |
| `scripts/restart-workbuddy.ps1` | 启动/重建 T0 容器 |
| `scripts/save-client-key.ps1` | 从剪贴板写 new-api 令牌 |
| `scripts/save-workbuddy-key.ps1` | 从剪贴板写 T0 API Key |
| `scripts/test-gateway.ps1` | 经 new-api 测试（模型/流式/工具） |
| `scripts/test-workbuddy.ps1` | 直连 T0 面板自检 |
| `scripts/test-t1-providers.ps1` | 直连验证 T1 云厂商 |
| `scripts/configure-newapi.ps1` | 建渠道 + 令牌 |

脚本说明见 [`scripts/README.md`](scripts/README.md)。

## 4. 常用命令

```powershell
# 看状态
docker ps --filter name=new-api
docker ps --filter name=openseek
docker ps --filter name=workbuddy

# 启动/更新
docker compose -f stack/docker-compose.yml up -d
docker compose -f stack/docker-compose.yml --profile workbuddy up -d

# 改 token/config 后重建 OpenSeek
docker compose -f stack/docker-compose.yml up -d --force-recreate openseek

# 日志
docker logs new-api --tail 100
docker logs openseek --tail 100
docker logs workbuddy --tail 100

# 测试
.\stack\scripts\test-gateway.ps1 -Model auto -TestTools
```

## 5. 排错

| 现象 | 先检查 |
|---|---|
| 渠道测试 `connection refused` | 上游容器是否运行；是否误填 `127.0.0.1` 而非容器服务名 |
| 渠道测试 404 | 代理地址是否多写了 `/v1`；模型名是否写错 |
| 401/403 | new-api 令牌是否正确；DeepSeek token 是否过期 |
| 首字很慢 | DeepSeek 网页版本身较慢（T2 约 20–38s）；看 `docker logs openseek` |
| 客户端 `client_gone` | 客户端超时/取消；降低 context/max 或调大超时 |
| 500 `INVALID_TOKEN` | DeepSeek 网页 token 过期；重新登录 `chat.deepseek.com`，运行 `set-token-from-clipboard.ps1` + `restart-openseek.ps1` |
| workbuddy 容器秒退 | `data/workbuddy/config.json` 是否已由 `init-workbuddy.ps1` 创建为**文件** |
| workbuddy 端口不通 | compose 里是否有 `WB2A_LISTEN=127.0.0.1:7863` |
| workbuddy `/v1/models` 为空 | 账号池为空或未登录成功，非故障（探活看 `/healthz`） |

T0 的完整排错表见 [`../docs/workbuddy-t0.md`](../docs/workbuddy-t0.md)。

## 6. 安全

- 不要把 33101/33266/33863 暴露到局域网/公网。
- 不要提交 `stack/.env`、`stack/client-key.txt`、`stack/workbuddy-key.txt`、`.sidecars/`、`data/`。
- WorkBuddy 国内版先单号；`x-device-token` 不要多号共用。

更多见 [`../docs/security.md`](../docs/security.md)。