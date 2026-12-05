# 当前阶段与目录

## 阶段

- 先跑通现成堆栈（new-api + OpenSeek）；自研技术栈尚未确定。
- 客户端只有 DSH，目前仍走 SoleAPI，未切到本地网关。
- 链路：`DSH -> new-api 127.0.0.1:33101 -> OpenSeek openseek:2666 -> DeepSeek 网页版`。
- 宿主端口统一 33xxx 段，登记表见 [architecture.md](architecture.md)。

## 目录

```text
.
├─ AGENTS.md               # 协作规则
├─ README.md               # 项目入口
├─ docs/                   # 跨模块文档
│  ├─ README.md            # 文档索引
│  ├─ stage-and-layout.md  # 本文件：当前阶段与目录
│  ├─ architecture.md      # 架构与组件关系
│  ├─ current-state.md     # 当前状态/已验证/已知问题
│  ├─ roadmap.md           # 下一阶段计划
│  ├─ security.md          # 密钥/网络/风控
│  ├─ sidecars.md          # 外部 sidecar 项目
│  ├─ deploy.md            # 跨机器部署/迁移
│  ├─ magpie.md            # Magpie 评估
│  ├─ 项目梳理-2026-12.md  # 阶段性快照
│  └─ ai-agent-提效调研-2026-11.md
├─ stack/                  # 运行栈（new-api + openseek）
│  ├─ docker-compose.yml
│  ├─ .env.example
│  ├─ openseek/            # OpenSeek 的 Dockerfile/说明
│  └─ scripts/             # PowerShell 运维脚本
├─ .sidecars/              # 第三方源码（gitignore）
└─ data/                   # Docker 数据（gitignore）
```

- 根目录只保留 `AGENTS.md`、`README.md` 与必要的配置入口。
- 运维脚本放 `stack/scripts/`，不要堆在根目录。
