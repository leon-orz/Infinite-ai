# AGENTS.md —— 本仓库的 Agent 约定

本文件由 DSH 注入到每个会话首轮。它写三件事：**你该怎么做**、**环境实测事实**，以及**项目结构、文档与运行约定**。

约定分三级，冲突时按序裁决：

1. **用户当轮指令** —— 最高，可覆盖本文件任何条款；
2. **本文件** —— 用户未表态时的默认值；
3. **系统默认行为** —— 本文件未覆盖时按此执行，并在当轮答复中注明该缺口。

## 一、必须遵守

1. **语言**：对话、代码注释、文档、提交信息一律简体中文；标识符与外部协议字段保持英文原拼写。
2. **不臆造**：自研技术栈尚未确定，不提前创建自研脚手架、构建脚本或部署流程；当前只维护已验证的运行栈（new-api + OpenSeek）。先给方案再动手。
3. **先判类型再动手**：从仓库实际文件（`package.json` / `pyproject.toml` / `go.mod` /
   `Cargo.toml` / 目录结构）判断本任务属于前端、后端、脚本、文档还是基础设施。
   **禁止**从用户过去的经历（如“平时做前端”）推断本项目属性；判断不了就问，附 2~3 个候选与推荐。
4. **改动要小而聚焦**：先读再改；不引入与任务无关的依赖、配置或重构；不顺手重排无关内容。
5. **破坏性操作先请示**：删除、覆盖、移动文件，批量改名，安装依赖，改写配置，重写关键文件，
   以及**任何涉及工作区之外的改动**——先说清影响范围与回退方式，得到用户当轮明确同意再执行。
   未回复即不推进；“通常都这么干”“自动模式”“之前同意过”一律不算授权，一次授权只覆盖那一次。
6. **不确定就停下来问**：给出判断依据 + 2~3 个候选 + 推荐；不空手提问，也不猜着开工。
7. **默认只做只读分析，不主动运行**测试、构建、lint、类型检查、端到端工具（如 `playwright`）。
   结论要说明依据哪些文件或事实；**未实际运行的必须标注“未验证”**，不得用“应该没问题”充数。
8. **任务清单要么收尾要么交底**：给最终答复前，清单里不得有“默默挂着不动”的项。
   真做完的标 `completed`；**没做的、失败或半途而废的，不得静默删除或伪装成成功**——
   须在答复里明确写出“哪几项没做/没做完、原因是什么，是丢弃还是留到下一轮”。
   信息落在答复里，清单只作进度指示。
9. **每轮开头标明身份与能力来源**：回复以 `我是 <身份>｜用到：<能力>` 开头，**压缩为一行、不展开**。
   身份：会话根代理写 `lead`，子代理写被分配的名字。能力按 ①工具 ②skill ③MCP ④其他 四类列，
   某类没有就写“无”，**不凑数、不为填空而罗列**。“其他”须涵盖工具/skill/MCP 之外的注入：
   指令文件（`AGENTS.md` / `CLAUDE.md` 及其 `.local` 变体、全局链与项目链）、隐含上下文
   （时间、工作目录、harness 环境、会话引用、子代理目录）、模型路由与推理档位。
   **单轮闲聊或纯澄清可省略**；涉及文件改动、技术判断或方案选择时必须写。
   **坦白边界**：指令注入与隐含上下文两类无法完整枚举（看不到系统提示全文），
   只报能确证的，报不全时标注“未完全枚举”，**不得编造**。
10. **不随便启动项目**：Agent 不得自行启动任何项目、服务、开发服务器或常驻后台进程
   （如 `npm run dev`、`pnpm dev`、`vite`、`uvicorn`、`flask run`、`docker compose up`、
   `python -m http.server`，以及用 `run_in_background` 起的等价命令）。
   原因：端口是独占资源，随意启动会让多个项目抢同一个端口（3000/3080/5173/8000/3001 等），
   表现为启动失败、请求被路由到别的项目，甚至让人误以为改动已生效，排查成本极高。
   确需启动时：先报**目标项目 + 端口 + 与现有进程是否冲突**，得到用户当轮明确同意再动手；
   启动前用 `Get-NetTCPConnection -LocalPort <端口>` 查占用，已被占用就换端口或停下来问，
   **不允许抢端口，也不允许为腾端口强杀别的进程**。用毕立即停掉并确认端口已释放；
   未启动、未验证的，在交付说明里如实标注。
   注：本文件第五条列出的启动命令同样受此约束，默认由用户执行，Agent 不代跑。

## 二、当前阶段与目录

- 阶段：**先跑通现成堆栈，再考虑自研**；自研技术栈尚未确定。
- 运行链路：`omp/dsh -> new-api -> OpenSeek -> DeepSeek 网页版`。
- 根目录只保留 `AGENTS.md`、`README.md` 和必要的配置入口；运维脚本统一放 `stack/scripts/`，不要堆在根目录。

```text
.
├─ AGENTS.md               # 本文件：协作规则
├─ README.md               # 项目入口
├─ .gitattributes          # 换行符与文本属性
├─ .editorconfig           # 编辑器约定
├─ .gitignore
├─ docs/                   # 跨模块文档、调研
│  ├─ README.md            # 文档索引
│  ├─ architecture.md      # 架构与组件关系
│  ├─ current-state.md     # 当前状态/已验证/已知问题
│  ├─ roadmap.md           # 下一阶段计划
│  ├─ security.md          # 密钥/网络/风控
│  ├─ sidecars.md          # 外部 sidecar 项目
│  ├─ deploy.md            # 跨机器部署/迁移
│  ├─ magpie.md            # Magpie 评估
│  └─ ai-agent-提效调研-2026-11.md  # AI / Agent 提效调研
├─ stack/                  # 运行栈（new-api + openseek）
│  ├─ README.md            # 本模块运行手册
│  ├─ docker-compose.yml
│  ├─ .env.example
│  ├─ openseek/            # OpenSeek 的 Dockerfile/说明
│  └─ scripts/             # PowerShell 运维脚本
├─ .sidecars/              # 第三方源码（gitignore）
└─ data/                   # Docker 数据（gitignore）
```

## 三、环境与工具（实测事实）

| 项 | 值 |
| --- | --- |
| 工作区 | `C:\zone\2demo\Infinite-ai`（本仓库根） |
| 系统 | Windows 11 + PowerShell 7（pwsh），`FullLanguage`；每次调用是独立进程，**不保留 `cd` 状态** |
| 找文件 / 搜内容 / 读文件 | 用 `glob` / `grep` / `read` 工具；本机 `PATH` **无 `rg`**，`bash` 也不在 `PATH` |
| 管道限制 | 用管道或变量捕获 git 等外部程序输出**会被拒**（`\\.\pipe\LOCAL\...` 访问被拒）；让它直接输出到 stdout |
| 行尾状态 | 全仓库 `i/lf w/lf`。若见 `w/crlf`：`git restore`/`checkout` 会**静默跳过不重写**，别反复试命令 |
| 中文路径 | git 输出里的 `\344\270\255` 式八进制转义是正常现象，**不代表文件名损坏** |
| 不纳管 | `.dsh-acl-recovery/`（DSH 工具链维护，已在 `.gitignore`；不删、不改、不纳入整理） |
| 技术栈 | 运行栈：Docker Compose + `new-api` 镜像 + OpenSeek（Python 3.11，容器内）；自研技术栈**尚未确定** |
| 运行依赖 | Docker Desktop（Linux 容器）；Node/Python 仅在本地调试时需要；uv 可选 |

## 四、文档单一事实来源

| 内容 | 唯一位置 |
|---|---|
| 协作规则 | `AGENTS.md` |
| 项目入口/快速开始 | `README.md` |
| 跨模块架构/组件关系 | `docs/architecture.md` |
| 当前状态/已验证/已知问题 | `docs/current-state.md` |
| 下一步计划 | `docs/roadmap.md` |
| 安全/密钥/风控 | `docs/security.md` |
| 外部 sidecar 说明 | `docs/sidecars.md` |
| 跨机器部署/迁移 | `docs/deploy.md` |
| Magpie 评估 | `docs/magpie.md` |
| 运行命令 | `stack/README.md` |
| OpenSeek 镜像/配置 | `stack/openseek/README.md` |
| 脚本说明 | `stack/scripts/README.md` |

规则：

- 行为变了，更新对应模块 README；状态变了，更新 `docs/current-state.md`；计划变了，更新 `docs/roadmap.md`。
- 不复制整段内容到多个文档，用相对链接。

## 五、常用命令

```powershell
# 新机器首次准备
.\stack\scripts\bootstrap.ps1

# 启动/更新整个栈
docker compose -f stack/docker-compose.yml up -d

# 改了 OpenSeek token/config 后重建
docker compose -f stack/docker-compose.yml up -d --force-recreate openseek

# 测试 new-api 网关
.\stack\scripts\test-gateway.ps1

# 看日志
docker logs new-api --tail 100
docker logs openseek --tail 100
```

## 六、脚本约定

- 每个脚本第一行 `$ErrorActionPreference = 'Stop'`。
- 用 `$PSScriptRoot` 定位路径，不依赖当前目录。
- 不在输出里打印 token/key；只提示写入路径。
- 新增脚本必须更新 `stack/scripts/README.md`。

## 七、安全与密钥

- 禁止提交：`stack/.env`、`stack/client-key.txt`、`.sidecars/**/.env`、`data/`。
- 服务只绑定 `127.0.0.1`；不要把 3001/2666 暴露到局域网或公网。
- WorkBuddy 国内版 `x-device-token` 一设备一账号；不要多号共用同一设备 token。
- 第三方 sidecar 只从可信来源获取，注意 LICENSE；不要把用户 token 发到聊天/文档。
- 日志可能包含请求元数据；对外分享前先脱敏。

## 八、交付与提交（分工）

**git 写操作由用户执行**：`add`、`commit`、`push`、`pull`、`fetch` 等由用户手动完成，Agent
**不代跑**（沙箱默认禁止写 `.git`，每次都要单独授权，摩擦大于收益）。只读查询
（`status` / `log` / `diff` / `ls-files` 等）不受此限，可照常执行。

Agent 的交付形式是**可直接复制粘贴的完整命令**（按当前 `git status` 的真实状态决定是否 `add`，
显式列出路径，不用 `git add -A`），并附规范提交信息：

- 标题：`类型: 中文简述`，类型取 `feat` `fix` `docs` `chore` `refactor` `test` `ci` `build`
  `perf` `style` `revert`；中文书写，不加句号。
- 正文：中文分条写**改了什么、为什么**；**一律简短干练**，能一条说清就不写两条，不复述 diff。
- 形式：单行 `git commit -m "标题" -m "正文"`，正文内换行用 PowerShell 的 `` `n ``；
  避免多行 here-string（收尾符须顶格，粘贴易出错）。

其他约定：

- 提交信息中文，类型前缀沿用 `feat/fix/docs/chore/refactor`。
- 提交前检查 `git status`，确认没有密钥/数据文件。
- 未经用户同意，不执行 `reset`、`rebase`、`clean`、`push` 等破坏性或远端操作。
- 大改动拆成可回退的小提交。
- 已推送的提交信息不要为“更规范”而改写（`--amend` 属禁止操作）。

## 九、与 OMP/DSH 的边界

- OMP/DSH 的配置由用户通过 cc-switch 管理；本仓库只提供网关地址/模型建议。
- 未经用户同意，不修改 `~/.omp`、`~/.dsh` 下的配置。
- 相关配置建议写在 `docs/current-state.md` / `docs/roadmap.md`，不直接写入用户配置。

## 十、下一步

见 `docs/roadmap.md`：WorkBuddy 单号 + panel → Trae → DSH → Magpie 实验。
