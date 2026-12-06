# T0：WorkBuddy / CodeBuddy 账号池
#
# 本目录只放**配置模板**；运行时数据在仓库根的 `data/workbuddy/`（gitignore）。
#
# - `config.example.json`：上游 misakano7545/workbuddy2api-panel 的默认配置（去掉注释），
#   由 `stack/scripts/init-workbuddy.ps1` 复制为 `data/workbuddy/config.json` 并注入随机
#   `api_key`；升级上游时可对照本文件补字段。
# - 账号凭证、state.json、日志、余额历史都不在仓库里。
#
# 用法、登录流程与联调清单见 `docs/workbuddy-t0.md`。