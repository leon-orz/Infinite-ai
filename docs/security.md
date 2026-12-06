# 安全与密钥

## 1. 密钥与敏感数据清单（只记路径，不记值）

| 路径 | 内容 | 是否入库 |
|---|---|---|
| `stack/.env` | `new-api` 的 `SESSION_SECRET` | 否 |
| `stack/client-key.txt` | `new-api` 客户端令牌（供测试脚本使用） | 否 |
| `stack/workbuddy-key.txt` | T0 WorkBuddy 面板 API Key（测试脚本用） | 否 |
| `data/new-api/` | `new-api` SQLite 数据库（含管理员、T1/T3 上游 API Key、令牌、日志） | 否 |
| `data/workbuddy/config.json` | T0 配置，含明文 `api_key`（上游设计如此） | 否 |
| `data/workbuddy/auths/` | T0 账号 OAuth 凭证（`workbuddy-<uid>.json`） | 否 |
| `data/workbuddy/data/` | T0 的 state、请求日志、余额历史、代理池 | 否 |
| `.sidecars/openseek/.env` | DeepSeek 网页 `userToken` | 否 |
| `.sidecars/openseek/config.json` | OpenSeek 本地配置 | 否（整个 `.sidecars/` 忽略） |
| `~/.dsh/profiles/web/cordis.patch.yml` | DSH provider 配置 | 不在本仓库 |

`.gitignore` 已覆盖 `.env`、`stack/.env`、`stack/client-key.txt`、`stack/workbuddy-key.txt`、
`.sidecars/`、`data/`（含 `data/workbuddy/`）。

提交前检查：

```powershell
git status --short
git check-ignore -v stack/.env stack/client-key.txt stack/workbuddy-key.txt .sidecars data
```

## 2. 网络暴露边界

- `new-api` 仅绑定 `127.0.0.1:33101`。
- `openseek` 仅绑定 `127.0.0.1:33266`；`new-api` 通过容器内部网络 `http://openseek:2666` 访问。
- `workbuddy`（T0）仅绑定 `127.0.0.1:33863`；`new-api` 通过容器内部网络 `http://workbuddy:7863` 访问。
- 完整端口表见 [architecture.md](architecture.md)。
- 严禁改成 `0.0.0.0` 或暴露到局域网/公网；若未来确需局域网访问，须先加认证、TLS 与防火墙白名单。

## 3. WorkBuddy 设备风控

国内 CodeBuddy/WorkBuddy 的 `x-device-token` 与「设备 + 账号」绑定：

- 同一个 `x-device-token` 给多个账号共用存在关联封号风险。
- T0 接入严格**只加 1 个号**，小流量验证。
- 后续若有多号需求，必须保证独立设备 token 与隔离环境，绝不使用他人分享的 device token。
- 面板 API Key 与账号凭证都属于敏感数据；`data/workbuddy/` 整目录按密钥对待。

## 4. 第三方 sidecar 安全

- `.sidecars/` 与 `data/workbuddy/` 下的第三方组件可能停更、失效或存在供应链风险。
- 只从可信来源获取，优先 MIT/Apache 等协议；复用或分发前核对 LICENSE。
- 固定版本，不盲目 `git pull`；升级前先备份 `.env`、`auths/` 与持久化数据。
- sidecar 会将 prompt/代码发往上游平台，不要在普通请求中混入不必要的生产密钥。
- OpenSeek 构建时通过 `stack/openseek/Dockerfile.dockerignore` 与 `.sidecars/openseek/.dockerignore` 双重排除 `.env`/`.venv`（2026-11-27 镜像检查通过：`NO_ENV`/`NO_VENV`）。

## 5. 日志与脱敏

- `new-api` 请求日志含模型、token 计数、渠道与错误信息；默认不开启完整 prompt 落盘，排障时临时打开用完即关。
- WorkBuddy 面板自带请求归档与运行日志（`data/workbuddy/data/`），同样可能含 prompt 片段，分享前必须脱敏。
- 分享日志、截图或报错前必须脱敏：去除 token、cookie、账号、本机路径与敏感代码片段。
- 若二期评估 Magpie 的本地脱敏，仍只能作为辅助防线，不能代替最小暴露原则。

## 6. 备份、恢复与轮换

**必须备份**（均不在 Git 中）：

- `data/new-api/`、`stack/.env`（两者须配套备份，缺 `SESSION_SECRET` 会影响会话/加密数据）。
- `.sidecars/openseek/.env`。
- `data/workbuddy/`（T0：`config.json` 含 `api_key`，`auths/` 含 OAuth 凭证，`data/` 含 state 与日志）。

**恢复顺序**：

1. 恢复 `data/new-api/` 与 `stack/.env`。
2. 执行 `docker compose -f stack/docker-compose.yml up -d`（T0 需加 `--profile workbuddy`）。
3. 恢复 sidecar 的 `.env` / 账号数据并重建 sidecar。
4. 用 `.\stack\scripts\test-gateway.ps1` 验证。

**密钥轮换**：

- `new-api` 管理员密码：在面板修改。
- 客户端令牌：泄露或换机时在 `new-api` 删除旧令牌、重建，并更新 `stack/client-key.txt` 与 DSH 配置。
- DeepSeek 网页 token：重新登录网页版，用 `set-token-from-clipboard.ps1` 更新后执行 `restart-openseek.ps1`。
- 云厂商 / 官方 API Key：在对应控制台重建，并在 `new-api` 渠道中替换。
- T0 WorkBuddy API Key：运行 `init-workbuddy.ps1 -Force -RotateKey` 后执行 `restart-workbuddy.ps1`。

## 7. 泄露应急

1. 立即停止相关容器/服务。
2. 轮换受影响的 token、API Key 或管理员密码。
3. 检查 `new-api` 与 sidecar 日志确认异常调用范围。
4. 运行 `git status` 检查是否有密钥被追踪；若已误提交，先轮换密钥再清理 Git 历史。
