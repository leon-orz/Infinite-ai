# Infinite-ai

本地 AI 网关项目：先把多个免费/低价上游串成本地 OpenAI 兼容入口，自研网关/统一面板属于后续阶段。

## 目标链路（四层兜底）

```text
DSH (OpenAI 兼容客户端)
  └─> new-api   http://127.0.0.1:33101/v1        唯一入口，统一模型名 auto / chat
        ├─ T0  workbuddy:7863   WorkBuddy/CodeBuddy 账号池（优先级 100）
        ├─ T1  腾讯混元 / 阿里百炼 / 火山方舟（HTTPS 直连，优先级 60）
        ├─ T2  openseek:2666    DeepSeek 网页版反代（优先级 20）
        └─ T3  DeepSeek 官方 API（付费保底，优先级最低）
```

## 当前状态（2026-12-06）

| 层 | 组件 | 状态 |
|---|---|---|
| 入口 | `new-api` | 2026-11-27 跑通，端口改 33xxx 后未复测 |
| T2 | `OpenSeek` | 2026-11-27 跑通（流式 + `tool_calls`），DeepSeek 网页 token 已过期需刷新 |
| T0 | `workbuddy2api-panel` | **代码与配置已开发完成，尚未联调**（开发机无 Docker） |
| T1 / T3 | 云厂商 / 官方 API | 未接入；`test-t1-providers.ps1` 已就绪待实测 |

- DSH 仍走外部配置，尚未切换；详见 [docs/current-state.md](docs/current-state.md)。
- 自研技术栈尚未确定，仓库里不提前建空脚手架。

## 快速开始

```powershell
# 新机器首次准备（已复制 DeepSeek userToken 时加 -DeepSeekTokenFromClipboard）
.\stack\scripts\bootstrap.ps1

# 可选：一并准备并启动 T0 WorkBuddy
.\stack\scripts\bootstrap.ps1 -WithWorkBuddy

# 建渠道与客户端令牌（-WhatIf 先预览）
.\stack\scripts\configure-newapi.ps1 -OpenSeek -WorkBuddy -CreateToken

# 验证
.\stack\scripts\test-gateway.ps1 -Model auto -TestTools
```

首次配置（DeepSeek token、new-api 管理员、渠道、客户端令牌）见 [stack/README.md](stack/README.md)；
T0 完整流程见 [docs/workbuddy-t0.md](docs/workbuddy-t0.md)；换机器部署见 [docs/deploy.md](docs/deploy.md)。

## 目录

```text
.
├─ AGENTS.md               # 协作规则
├─ README.md               # 项目入口
├─ .gitattributes          # 换行符与文本属性
├─ .editorconfig           # 编辑器约定
├─ .gitignore
├─ docs/                   # 跨模块文档、调研
│  └─ workbuddy-t0.md      # T0 接入全流程
├─ stack/                  # 运行栈
│  ├─ docker-compose.yml   # new-api + openseek + workbuddy(profile)
│  ├─ .env.example
│  ├─ openseek/            # OpenSeek Dockerfile（T2）
│  ├─ workbuddy/           # T0 配置模板
│  └─ scripts/             # PowerShell 运维脚本
├─ .sidecars/              # 第三方源码（gitignore）
└─ data/                   # Docker 数据（gitignore，含 data/workbuddy）
```

## 文档

- [docs/README.md](docs/README.md)：文档索引与维护约定
- [docs/architecture.md](docs/architecture.md)：架构、组件边界、端口登记表
- [docs/current-state.md](docs/current-state.md)：当前状态、已验证、断点与已知问题
- [docs/roadmap.md](docs/roadmap.md)：四层兜底决策与阶段计划
- [docs/workbuddy-t0.md](docs/workbuddy-t0.md)：T0 WorkBuddy 部署、登录、自检、接 new-api
- [docs/sidecars.md](docs/sidecars.md)：OpenSeek / WorkBuddy / Trae 等 sidecar 选型
- [docs/security.md](docs/security.md)：密钥、网络、风控
- [docs/deploy.md](docs/deploy.md)：跨机器部署与迁移
- [docs/magpie.md](docs/magpie.md)：Magpie 评估（二期）
- [docs/项目梳理-2026-12.md](docs/项目梳理-2026-12.md)：阶段性复盘（归档）
- [docs/ai-agent-提效调研-2026-11.md](docs/ai-agent-提效调研-2026-11.md)：AI / Agent 提效调研（归档）
- [stack/README.md](stack/README.md)：运行手册
- [stack/scripts/README.md](stack/scripts/README.md)：脚本说明

## 相关项目

原“游戏匣”Electron 客户端不在本仓库；历史路径为 `C:\Zone\1code\game-demo`（本机未找到该目录）。

## 安全

- 服务只监听 `127.0.0.1`，端口段 `33xxx`。
- 不提交 `.env`、`client-key.txt`、`workbuddy-key.txt`、`.sidecars/`、`data/`。
- WorkBuddy 国内版一设备一账号，先单号。