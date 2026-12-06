# 跨机器部署与迁移

结论：**支持在另一台 Windows 电脑部署**。`git clone` 后运行 `bootstrap.ps1` 可自动准备大部分本地文件与容器；第三方 sidecar 源码、密钥与 `new-api` 网页端初始化仍需本地完成。

> 历史验证记录（2026-11-27 干净克隆 `bootstrap.ps1 -NoStart` 与镜像检查）见 [current-state.md](current-state.md)。

## 1. 前置条件

- Windows 10/11 + PowerShell（建议 **PowerShell 7+**；避免 Windows PowerShell 5.1 写 UTF-8 BOM 影响 `.env` 解析）。
- Docker Desktop 已安装、已启动（Linux 容器模式），且 `docker` 命令已在 `PATH` 中可用。
- Git 已安装；Node/Python 非必需（OpenSeek 在容器内运行）。
- 宿主端口 `33101`、`33266` 未被占用（端口规则与冲突调整见 [architecture.md](architecture.md)）。

## 2. 全新部署（不迁移旧数据）

### 2.1 一键准备（推荐）

```powershell
git clone <repo-url>
cd Infinite-ai

# 基础准备并启动
.\stack\scripts\bootstrap.ps1

# 若已复制 DeepSeek userToken 到剪贴板
.\stack\scripts\bootstrap.ps1 -DeepSeekTokenFromClipboard

# GitHub 访问慢时，改用手动下载的 OpenSeek zip
.\stack\scripts\bootstrap.ps1 -OpenSeekZip C:\path\OpenSeek-main.zip

# 仅准备文件、不检查 Docker、不启动容器
.\stack\scripts\bootstrap.ps1 -NoStart
```

`bootstrap.ps1` 会自动完成：检查 Docker（`-NoStart` 跳过）→ 生成 `stack/.env`（随机 `SESSION_SECRET`）→ 准备 `.sidecars/openseek` 与 `.dockerignore` → 创建/写入 `.sidecars/openseek/.env` → 启动 `new-api`（若 token 已就绪则同时构建启动 `openseek`）。

> 若需完全手工准备，按 [../stack/README.md](../stack/README.md) 第 2 节执行；本文不重复抄录手工步骤。

### 2.2 必须手工完成的后续步骤

`bootstrap.ps1` 不会代填密钥或改动客户端，启动后需按 [../stack/README.md](../stack/README.md) 完成：

1. 打开 `http://127.0.0.1:33101` 创建 `new-api` 管理员账号。
2. 添加渠道（OpenSeek 填 `http://openseek:2666`，不带 `/v1`；阶段 1 起按 [roadmap.md](roadmap.md) 添加 T1/T3 渠道与 `auto` 映射）。
3. 创建客户端令牌，复制后运行 `.\stack\scripts\save-client-key.ps1`。
4. 配置 DSH 指向 `http://127.0.0.1:33101/v1`（配置方式需与 `cc-switch` 保持唯一管理，避免互相覆盖）。
5. 运行 `.\stack\scripts\test-gateway.ps1` 验证。

## 3. 迁移现有实例（保留管理员/渠道/令牌/日志）

以下内容均被 `.gitignore` 排除，迁移时需通过安全通道（U 盘 / 加密包 / 密码管理器）额外复制：

| 内容 | 路径 | 说明 |
|---|---|---|
| `new-api` 密钥 | `stack/.env` | **必须与 `data/new-api` 配套迁移** |
| `new-api` 数据 | `data/new-api/` | SQLite、管理员、渠道、令牌、日志 |
| OpenSeek 源码 | `.sidecars/openseek/` | 可拷贝或在新机器重新 clone |
| DeepSeek token | `.sidecars/openseek/.env` | 敏感；迁移后建议轮换 |
| 客户端 key | `stack/client-key.txt` | 可选，也可在新机器重新保存 |
| DSH 配置 | `~/.dsh/` | 不在仓库；仅迁移 provider 片段，勿整目录覆盖 |

迁移步骤：

1. 在新机器 `git clone` 仓库。
2. 安全复制上表文件到对应路径（勿经 Git 或聊天工具传输）。
3. 启动并构建：`docker compose -f stack/docker-compose.yml up -d --build`。
4. 运行 `.\stack\scripts\test-gateway.ps1` 验证；检查 `git status` 确认无密钥被纳入跟踪。

## 4. Windows 与跨平台注意事项

- **Docker 未就绪**：确保 Docker Desktop 运行且 `docker version` 在当前终端可用，否则 compose 会报连接失败。
- **脚本执行策略**：若 PowerShell 禁止运行 `.ps1`，临时执行 `Set-ExecutionPolicy -Scope Process Bypass`。
- **路径无关**：`stack/scripts/` 下的脚本均基于 `$PSScriptRoot` 定位，可在仓库任意目录运行。
- **跨平台**：`stack/docker-compose.yml` 本身跨平台，但 `stack/scripts/*.ps1` 按 Windows PowerShell 编写；macOS/Linux 需直接运行 `docker compose` 或改写脚本（暂未验证）。
- **安全要求**：端口只绑 `127.0.0.1`、迁移后建议轮换 token/令牌，详见 [security.md](security.md)。
