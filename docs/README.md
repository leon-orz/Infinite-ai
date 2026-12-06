# 文档索引

本文档为 `docs/` 的总目录。文档按「单一事实来源（SSOT）」分工维护，避免同一份配置或状态在多处重复。

## 1. 核心活文档（日常维护）

按此顺序快速建立全局认知：

1. [../README.md](../README.md) — 项目入口与快速开始
2. [../AGENTS.md](../AGENTS.md) — 协作规则与环境约束
3. [stage-and-layout.md](stage-and-layout.md) — 当前阶段与仓库目录结构
4. [architecture.md](architecture.md) — 架构、组件边界与端口登记表
5. [current-state.md](current-state.md) — 当前运行状态、已验证项与阻塞断点
6. [roadmap.md](roadmap.md) — 四层兜底决策、阶段计划与开放问题

## 2. 专题规范与运维

- [security.md](security.md) — 密钥清单、网络暴露边界、风控与备份恢复
- [deploy.md](deploy.md) — 跨机器全新部署与现有实例迁移
- [sidecars.md](sidecars.md) — 外部 sidecar 选型、接入规范与号池边界
- [workbuddy-t0.md](workbuddy-t0.md) — T0 WorkBuddy/CodeBuddy 接入全流程（部署、登录、自检、接 new-api）
- [../stack/README.md](../stack/README.md) — 运行栈操作手册（首次配置、常用命令、排错）
- [../stack/openseek/README.md](../stack/openseek/README.md) — OpenSeek 镜像构建与配置说明
- [../stack/workbuddy/README.md](../stack/workbuddy/README.md) — T0 配置模板说明
- [../stack/scripts/README.md](../stack/scripts/README.md) — PowerShell 运维脚本说明

## 3. 选型评估与历史归档

- [magpie.md](magpie.md) — Magpie 源码研读与二期 A/B 评估计划
- [项目梳理-2026-12.md](项目梳理-2026-12.md) — 2026-12 阶段性时间线与复盘（归档）
- [ai-agent-提效调研-2026-11.md](ai-agent-提效调研-2026-11.md) — AI / Agent 提效方法独立调研（归档）

## 4. 文档职责与维护约定

| 文档 | 唯一负责的内容 | 何时更新 |
|---|---|---|
| [../README.md](../README.md) | 项目入口、快速开始命令 | 入口或启动方式变化 |
| [../AGENTS.md](../AGENTS.md) | 协作规则、工具与提交规范 | 协作约定变化 |
| [stage-and-layout.md](stage-and-layout.md) | 当前阶段定位、顶层目录结构 | 阶段切换或目录结构变化 |
| [architecture.md](architecture.md) | 架构图、组件职责、端口登记表、协议边界 | 架构或端口变化 |
| [current-state.md](current-state.md) | 已验证能力、实测环境状态、当前断点与已知问题 | 每次运行验证或环境状态变化 |
| [roadmap.md](roadmap.md) | 架构决策、阶段任务清单、验收标准、开放问题 | 阶段推进或决策调整 |
| [security.md](security.md) | 密钥清单、网络隔离、风控、备份/轮换/应急 | 安全策略或新增密钥/端口 |
| [deploy.md](deploy.md) | 跨机器部署路径、迁移清单、Windows 注意事项 | 部署或迁移流程变化 |
| [sidecars.md](sidecars.md) | 外部 sidecar 调研结论与接入规范 | 新增、替换或淘汰 sidecar |
| [workbuddy-t0.md](workbuddy-t0.md) | T0 WorkBuddy 部署步骤、配置要点、排错与验收清单 | T0 接入方式或联调结论变化 |
| [../stack/README.md](../stack/README.md) | 运行栈手工步骤、常用命令、排错表 | 运行栈或运维命令变化 |

### 维护原则

- **状态只在 [current-state.md](current-state.md) 维护**，计划只在 [roadmap.md](roadmap.md) 维护，端口只在 [architecture.md](architecture.md) 登记。
- **跨模块内容放 `docs/`**，模块运行细节放对应子目录的 `README.md`（如 `stack/README.md`）。
- **不跨文档复制大段步骤或表格**；需要引用时使用相对链接。
- **历史快照与独立调研只留存时间线、复盘或原始调研**，与活文档冲突时一律以活文档为准。
