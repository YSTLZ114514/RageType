# RageType · OpenTypeless 中文语音输入

Windows 桌面定制版，基于 [OpenTypeless 1.1.100](https://github.com/tover0314-w/opentypeless/tree/115fcd21b941f2fd0d7e3f47a201ebf5cc7608dc)。这个仓库现在维护的是 **OpenTypeless 客户端和本地语音服务**，不再使用旧的 Sotto 启动脚本。这里是源码存档，不是预装模型的安装包。

## 怎么用

- **按住 F8 说话，松开后粘贴**，不自动发送。默认不开机自启。
- **Ctrl + Shift + F9** 在三种文字模式之间切换。**Ctrl + Alt + Shift + V** 粘贴上一条结果。
- **模型 → 本地语音识别**：Qwen3-ASR 0.6B 速度优先，1.7B 精度优先。识别和文字整理是两步，切换 DeepSeek 不会把语音识别改成云端。
- **模型 → AI 模型 → 服务商**：默认本地千问 4B，也可以选 DeepSeek 并填写自己的地址、模型名和密钥。选云端时会把待整理的文字发给所选服务商，并释放本地文字模型。密钥由客户端凭据功能管理，不要写进仓库。

| 模式 | 输出 |
| --- | --- |
| 原话校对 | 保留语气和原意，修正明显错词、断句和标点 |
| 提示词模式 | 把口述写成可直接发给 AI 的提示词，不替你执行或回答 |
| 专业模式 | 在本地或云端使用 Reframe 和 Sharpen，明确术语、目标与约束 |

## 从源码部署

按 [Windows 部署说明](windows-voice/README.md) 构建并配置运行目录。桌面只需给 `OpenTypeless/client/opentypeless.exe` 创建一个快捷方式。单独运行开发版不等于启动整套服务。

## 来源与许可

本仓库是独立维护的源码快照，不是官方发行版。保留 [OpenTypeless MIT 许可证](LICENSE)、[第三方声明](THIRD_PARTY_NOTICES.md) 和 [上游说明](README.upstream.md)。专业模式包含 [Cursor pstack](https://github.com/cursor/plugins/tree/main/pstack/skills) 的两份 Skill，见 [MIT 许可证](windows-voice/PSTACK-LICENSE.txt)。模型、Python 和推理引擎需另行获取，遵循各自许可。上游下载和更新不包含本定制版改动。

## 许可范围

本仓库中由 YSTLZ114514 有权授权的原创部分采用 [MITNC-1.0](LICENSE)，排除 Anthropic 等协议列明的主体，其他使用者可按条款商用。上游代码和第三方内容沿用各自许可，既有授权保持有效。
