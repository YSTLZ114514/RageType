# Windows 本地部署

需要 Windows x64、WebView2、Node.js/npm、Rust 和 [Tauri 2 Windows 构建依赖](https://v2.tauri.app/start/prerequisites/)。在仓库根目录用 PowerShell 执行：

```powershell
npm ci
npm run build
Push-Location src-tauri
cargo build --locked --release --features tauri/custom-protocol --bin opentypeless
Pop-Location
```

按下面的目录布局准备独立安装副本。**目录名 `OpenTypeless/client` 是启动本地服务的识别条件。** `Engine` 和 `OpenTypeless` 是同级目录。未自定义 Cargo 产物路径时，客户端在 `src-tauri/target/release/`。

```text
portable/
  Engine/llama-server.exe、配套 DLL、qwen.gguf
  OpenTypeless/
    client/opentypeless.exe、WebView2Loader.dll（动态加载时需要）
    runtime/python.exe、pythonw.exe、完整 Python 3.12 x64 运行环境
    deps/          Python 依赖
    asr/           0.6B 模型（默认）
    asr17/         1.7B 模型（切换到精度优先时需要）
    data/settings.json
    launcher.pyw
    bridge.py
```

1. 准备完整的 Python 运行环境，放在 `runtime/` 下，确认 `python.exe -m pip --version` 可以运行。不要只复制两个 exe。
2. 使用适配 sherpa-onnx 的 Qwen3-ASR int8 模型，例如 [0.6B](https://huggingface.co/csukuangfj2/sherpa-onnx-qwen3-asr-0.6B-int8-2026-03-25)。各模型目录直接包含 `conv_frontend.onnx`、`encoder.int8.onnx`、`decoder.int8.onnx`、`merges.txt`、`tokenizer_config.json` 和 `vocab.json`。如分词器文件在 `tokenizer/` 下，将这三个分词器文件复制到对应模型目录根部。
3. 本地整理使用 [llama.cpp Windows Vulkan x64](https://github.com/ggml-org/llama.cpp/releases/tag/b13269) 和 [Qwen3-4B-Instruct-2507 Q4_K_M](https://huggingface.co/unsloth/Qwen3-4B-Instruct-2507-GGUF)，把 GGUF 重命名为 `qwen.gguf`。界面里的本地 Ollama 选项指向本项目的兼容服务，不需要另装 Ollama。
4. 从仓库根目录执行以下步骤。更新前完全退出旧进程；已有配置不会被默认模板覆盖。

```powershell
$ErrorActionPreference = 'Stop'
$homeDir = 'portable/OpenTypeless'
New-Item -ItemType Directory -Force "$homeDir/client", "$homeDir/data" | Out-Null
Copy-Item src-tauri/target/release/opentypeless.exe "$homeDir/client/"
if (Test-Path src-tauri/target/release/WebView2Loader.dll) {
  Copy-Item src-tauri/target/release/WebView2Loader.dll "$homeDir/client/"
}
Copy-Item windows-voice/launcher.pyw, windows-voice/bridge.py $homeDir
& "$homeDir/runtime/python.exe" -m pip install -r windows-voice/requirements.txt --target "$homeDir/deps"
if ($LASTEXITCODE) { throw 'Python dependencies failed' }
if (!(Test-Path "$homeDir/data/settings.json") -and !(Test-Path "$homeDir/data/settings.last-good")) {
  Copy-Item windows-voice/defaults.json "$homeDir/data/settings.json"
}
```

5. 打开 `client/opentypeless.exe`，等模型页显示就绪。`127.0.0.1:18766/health` 是语音桥接服务，`127.0.0.1:18767/health` 只在本地千问启用时可用。默认按住 F8 录音；端口或快捷键冲突时，检查 `launcher.log`、`asr.err`、`llm.err` 和 `client.status`。完全退出客户端会停止服务。

不要提交安装目录、日志、个人配置、语音记录或模型文件。默认模板仅供初始化，不包含个人密钥或中转站配置。
