# Infinite-ai

本地 AI 网关项目：当前阶段**先跑通现成堆栈**（new-api + OpenSeek），自研网关/统一面板属于后续阶段。

## 当前链路

```text
omp / dsh
  -> new-api        http://127.0.0.1:3001/v1
       -> openseek  http://openseek:2666
            -> DeepSeek 网页版
```

- `new-api`：统一入口、渠道/令牌/日志/优先级。
- `OpenSeek`：把 DeepSeek 网页版封装成 OpenAI 兼容接口。
- OMP 已接通（当前 DeepSeek 网页 token 需刷新）；DSH 尚未切换。
- WorkBuddy / Trae 是下一阶段。

## 状态

- 运行栈已验证可用；当前问题主要是 DeepSeek 网页 token 会过期，需要重新取 token 后重建 openseek。
- 自研技术栈尚未确定，仓库里不提前建空脚手架。
- 下一步见 [docs/roadmap.md](docs/roadmap.md)。

## 快速开始

```powershell
# 新机器首次准备（已复制 DeepSeek userToken 时加 -DeepSeekTokenFromClipboard）
.\stack\scripts\bootstrap.ps1

# 已有环境：启动 + 测试
docker compose -f stack/docker-compose.yml up -d
.\stack\scripts\test-gateway.ps1
```

首次配置（DeepSeek token、new-api 管理员、渠道、客户端令牌）见 [stack/README.md](stack/README.md)。换机器部署见 [docs/deploy.md](docs/deploy.md)。

## 目录

```text
.
├─ AGENTS.md               # 协作规则
├─ README.md               # 项目入口
├─ .gitattributes          # 换行符与文本属性
├─ .editorconfig           # 编辑器约定
├─ .gitignore
├─ docs/                   # 跨模块文档、调研
├─ stack/                  # 运行栈（new-api + openseek）
│  ├─ docker-compose.yml
│  ├─ .env.example
│  ├─ openseek/
│  └─ scripts/
├─ .sidecars/              # 第三方源码（gitignore）
└─ data/                   # Docker 数据（gitignore）
```

## 文档

- [docs/README.md](docs/README.md)：文档索引
- [docs/architecture.md](docs/architecture.md)：架构与组件关系
- [docs/current-state.md](docs/current-state.md)：当前状态、已验证、已知问题
- [docs/roadmap.md](docs/roadmap.md)：下一阶段计划
- [docs/security.md](docs/security.md)：密钥、网络、风控
- [docs/sidecars.md](docs/sidecars.md)：OpenSeek / WorkBuddy / Trae 等 sidecar
- [docs/deploy.md](docs/deploy.md)：跨机器部署与迁移
- [docs/magpie.md](docs/magpie.md)：Magpie 评估
- [docs/ai-agent-提效调研-2026-11.md](docs/ai-agent-提效调研-2026-11.md)：AI / Agent 提效调研
- [stack/README.md](stack/README.md)：运行手册
- [stack/scripts/README.md](stack/scripts/README.md)：脚本说明

## 相关项目

原「游戏匣」Electron 客户端在 `C:\Zone\1code\game-demo`，不在本仓库。

## 安全

- 服务只监听 `127.0.0.1`。
- 不提交 `.env`、`client-key.txt`、`.sidecars/`、`data/`。
- WorkBuddy 国内版一设备一账号，先单号。
