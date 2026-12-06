# 当前阶段与目录

## 1. 当前阶段

- **定位**：本地 AI 网关项目，先跑通成熟运行栈（`new-api` + sidecar），自研网关/统一面板留到后续阶段（当前不建空脚手架）。
- **已验证阶段（Phase 1）**：`new-api` + `OpenSeek`（DeepSeek 网页版）链路结构、流式与 `tool_calls` 已于 2026-11-27 验证通过。
- **下一阶段目标**：以 `new-api` 为唯一入口，落地四层兜底（`T0 WorkBuddy → T1 腾讯/阿里/火山 → T2 OpenSeek → T3 DeepSeek 官方 API`），并将 DSH 切换至本地网关；详细计划见 [roadmap.md](roadmap.md)。
- **当前运行态**：客户端尚未切换至本地网关；宿主端口统一使用 `33xxx` 段（登记表见 [architecture.md](architecture.md)）；实测状态与断点见 [current-state.md](current-state.md)。

## 2. 仓库目录

```text
.
├─ AGENTS.md                      # 协作规则与工具/提交规范
├─ README.md                      # 项目入口与快速开始
├─ .editorconfig                  # 编辑器格式约定
├─ .gitattributes                 # 仓库统一 LF 换行符规则
├─ .gitignore                     # 忽略运行数据、密钥与第三方源码
├─ docs/                          # 跨模块文档（详见 docs/README.md）
│  ├─ README.md                   # 文档索引与维护约定
│  ├─ stage-and-layout.md         # 本文件：当前阶段与目录
│  ├─ architecture.md             # 架构、组件边界与端口登记表
│  ├─ current-state.md            # 运行状态、已验证项与断点
│  ├─ roadmap.md                  # 四层兜底决策与阶段计划
│  ├─ security.md                 # 密钥、网络、风控与备份
│  ├─ deploy.md                   # 跨机器部署与迁移
│  ├─ sidecars.md                 # 外部 sidecar 选型与接入
│  ├─ magpie.md                   # Magpie 评估（二期备选）
│  ├─ 项目梳理-2026-12.md          # 2026-12 阶段性复盘（归档）
│  └─ ai-agent-提效调研-2026-11.md # AI / Agent 提效调研（归档）
├─ stack/                         # 运行栈（new-api + openseek）
│  ├─ README.md                   # 运行手册与排错
│  ├─ docker-compose.yml          # 容器编排
│  ├─ .env.example                # new-api 环境变量模板
│  ├─ openseek/                   # OpenSeek Dockerfile 与说明
│  └─ scripts/                    # PowerShell 运维脚本
├─ .sidecars/                     # 第三方 sidecar 源码（gitignore）
└─ data/                          # Docker 持久化数据（gitignore）
```

## 3. 目录约束

- 根目录只保留 `AGENTS.md`、`README.md` 与仓库级配置文件，不堆运维脚本或临时文件。
- 运维脚本统一放在 `stack/scripts/`，通过 `$PSScriptRoot` 定位路径。
- 第三方源码、密钥与运行数据严禁入库，由 `.gitignore` 隔离（详见 [security.md](security.md)）。
