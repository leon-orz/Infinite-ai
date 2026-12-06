# 第三方来源与许可证

[Infinite-ai 的 MIT 许可证](LICENSE)适用于本项目有权授权的原创内容，不替换下列第三方项目或随本仓库分发的第三方材料的原许可。开源软件许可证不授予模型服务、账号或 API 的使用权限；使用这些服务须遵守相应服务条款。

| 第三方项目 | 接入方式 | 上游许可证 |
|---|---|---|
| [New API](https://github.com/QuantumNous/new-api) | [Compose](stack/docker-compose.yml) 引用 `calciumion/new-api` 镜像；源码及镜像未随本仓库分发。 | [GNU AGPL v3](https://github.com/QuantumNous/new-api/blob/main/LICENSE)，另见上游 [NOTICE](https://github.com/QuantumNous/new-api/blob/main/NOTICE)。 |
| [OpenSeek](https://github.com/reth-team/OpenSeek) | 部署时准备上游源码并[本地构建](stack/openseek/README.md)；源码及构建出的镜像未随本仓库分发。 | [MIT](https://github.com/reth-team/OpenSeek/blob/main/LICENSE)。 |
| [workbuddy2api-panel](https://github.com/misakano7545/workbuddy2api-panel) | Compose 引用上游镜像；本仓库另包含改编的配置模板。 | [MIT](https://github.com/misakano7545/workbuddy2api-panel/blob/main/LICENSE)，模板声明见下文。 |

如果另行发布镜像、二进制或离线包，请按实际打包版本保留相关版权和许可声明，并履行适用的源码提供义务。此处的来源链接不是发行包的完整依赖清单。

## WorkBuddy 配置模板

[本仓库的配置模板](stack/workbuddy/config.example.json)基于[上游模板](https://github.com/misakano7545/workbuddy2api-panel/blob/main/config.example.json)调整，包含本地部署用的占位 Key 和配置。原始引用的精确提交未记录。随模板保留下列[上游许可](https://github.com/misakano7545/workbuddy2api-panel/blob/main/LICENSE)：

```text
MIT License

Copyright (c) 2026 Sliverkiss (original project: https://github.com/Sliverkiss/workbuddy2api)
Copyright (c) 2026 linguo2625469 (fork: https://github.com/linguo2625469/workbuddy2api-panel)
Copyright (c) 2026 misakano7545 (this fork: https://github.com/misakano7545/workbuddy2api-panel)

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```
