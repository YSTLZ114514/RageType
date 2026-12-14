# RageType · 愤怒输入法

**按住 F8，随便喷。松手，等它把提示词贴进输入框。**

看 xQc 录播看爽了。这哥们对着 AI 喷了半天，居然就把需求讲完了。我也想这么干，但每次喷完还得自己回去改错别字，气都消了。

所以我给自己配了两个本地 AI。一个听我说了啥，一个把我说的那一大坨翻译成人话。最后按不按回车，归我。

最爽的是切到 **Reframe + Sharpen（本地简化版）**，我连专业术语都不用会。Reframe 帮我把大白话换成行话，Sharpen 帮我说清楚到底要啥、怎么算做对了。我对着麦喷一堆弱智提示词，松手就能拿到一段更专业的需求。

[**下载 Windows 版 ZIP**](https://github.com/YSTLZ114514/RageType/releases/latest/download/RageType-Windows-x64.zip) · [看三套提示词](prompts.json) · [反馈问题](https://github.com/YSTLZ114514/RageType/issues)

## 喷一句试试

给本地 Qwen3-4B 同一段口述文字，三套预设实际输出如下。这里测的是文字整理，没经过麦克风。

> 哎你帮我看下那个导出，我他妈点了一下结果下了两个文件，你先别改代码啊，先告诉我为啥。

| 模式 | 松手以后 |
| --- | --- |
| 原话校对 | 哎，你帮我看下那个导出，我他妈点了一下，结果下了两个文件，你先别改代码啊，先告诉我为啥。 |
| **提示词模式 · 默认** | 帮我查看一下导出功能的问题：我点击导出后下载了两个文件，你先别修改代码，先告诉我这是为什么。 |
| Reframe + Sharpen 本地简化版 | 帮我看看导出功能的问题，我点了一下居然下载了两个文件，你先别改代码，先告诉我具体原因是什么。 |

我最在乎的是那句 **先别改代码**。模型有时会听错、漏字或改掉原意。数字、否定和重要指令，发送前扫一眼。

## 第一次用

准备 Windows 10/11 x64、麦克风和 WebView2 Runtime。建议留出 6 GB 硬盘空间。首次需要从 GitHub 和 Hugging Face 下载约 3.6 GB，之后语音识别和改写都在本机跑，无需云端 API Key。

1. 把 ZIP **完整解压**到可写目录，例如 D:\RageType。双击 **Install.cmd**，等提示准备就绪。安装器逐个核对 [SHA-256](assets.json)。
2. 双击 **Start.cmd**。看到 Sotto 后打开记事本，点一下空白处，按住 **F8** 说话，松手等几秒。默认只粘贴，不自动发送。
3. 想保留脏话，去 Sotto 的 AI Processing 设置里选「原话校对」。想整理需求，选「提示词模式」或「Reframe + Sharpen（本地简化）」。
4. 用完等粘贴结束，从托盘退出 Sotto，再点 **Stop.cmd** 关闭模型。下次直接 Start。

## 卡住了？

- **下载慢或断了**　重新运行 Install.cmd 续传。支持系统代理和 HTTPS_PROXY。若服务器不支持续传，删除报错对应的 .part 再试。也可以按 assets.json 中的 path 把文件放进 runtime 目录再运行安装。
- **显存不够**　先 Stop，再用 **Start-CPU.cmd** 禁用模型 GPU 卸载。CPU 模式也使用同一套 Vulkan 构建。启动失败看 runtime/server.log。
- **按 F8 没反应**　检查 Windows 麦克风权限、默认录音设备和快捷键冲突。确认没有其他 Sotto 实例或程序占用 18765。先用普通权限的记事本测试。
- **没说话却粘贴“系统”或一串词**　先将 Sotto 的识别语言从「中文」改为「自动」，再停用包含大量常用词的词库。新安装默认自动识别、不预置热词；重装不会覆盖已有设置，可运行 Check.cmd 检查。实测 Qwen3-ASR 0.6B 在 18 组模拟静音、底噪和按键声下，固定中文时均有误输出，自动识别时均为空；正常说“系统”仍能识别。Sotto 0.4.4 未检测到人声时仍可能转写原音频，因此这只能降低误识别率，不能保证过滤所有噪声。
- **检查安装**　运行 Check.cmd 复核下载文件、本地服务地址和活跃识别热词数量。重装保留当前配置。想恢复预设，先退出，把 runtime/Sotto/data/config.json 改名备份，再运行 Install.cmd。
- **长句被截断**　上下文为 4096 tokens，包含指令、原文和输出。长需求分几段说更稳。

## 数据留在哪

安装目录里的 runtime 包含程序、模型、日志和 Sotto 的本地历史。默认关闭调试录音和遥测，历史保留期设为一天。文字会经过剪贴板，请留意剪贴板同步。模型接口只监听 127.0.0.1:18765，无鉴权，其他本地程序也能访问。不要把端口开放到公网。

分享请发上面的下载链接，别把自己用过的 runtime 一起打包。卸载前先退出并备份需要的历史，再删除解压目录。

## 谁干了哪部分

RageType 负责 Windows 安装、启停、中文配置和三套整理提示词。上游程序与权重按各自许可从原站下载，发布包只带脚本、清单和预设。

- [Sotto 0.4.4](https://github.com/stofll/Sotto/releases/tag/v0.4.4) 负责录音、快捷键、语音识别流程和粘贴。
- [Qwen3-ASR 0.6B INT8](https://huggingface.co/csukuangfj2/sherpa-onnx-qwen3-asr-0.6B-int8-2026-03-25) 把语音转成文字。
- [llama.cpp](https://github.com/ggml-org/llama.cpp/releases/tag/b13269) 在本机运行 [Qwen3-4B-Instruct-2507 Q4_K_M](https://huggingface.co/unsloth/Qwen3-4B-Instruct-2507-GGUF) 整理文字。
- 第三套预设借鉴 Cursor Pstack 的 [Reframe](https://github.com/cursor/plugins/tree/main/pstack/skills/reframe) 和 [Sharpen](https://github.com/cursor/plugins/tree/main/pstack/skills/sharpen)。仅做本地改写，不会联网调研或运行完整 Skill。
