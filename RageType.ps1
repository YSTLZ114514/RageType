param([ValidateSet('Install','Start','Stop','Check')][string]$Action='Start',[switch]$Cpu)
$ErrorActionPreference='Stop'
$root=Join-Path $PSScriptRoot runtime
$cfg=Join-Path $root 'Sotto\data\config.json'
$engine=Join-Path $root 'Engine\llama-server.exe'
$app=Join-Path $root 'Sotto\Sotto.exe'
$model=Join-Path $root 'Engine\qwen.gguf'
$endpoint='http://127.0.0.1:18765'
$assets=Get-Content -LiteralPath "$PSScriptRoot\assets.json" -Raw -Encoding UTF8 | ConvertFrom-Json

function Write-FirstConfig {
    if(Test-Path -LiteralPath $cfg){return}
    $profiles=foreach($p in (Get-Content -LiteralPath "$PSScriptRoot\prompts.json" -Raw -Encoding UTF8 | ConvertFrom-Json)){
        @{
            id=$p.id; name=$p.name; system_prompt=$p.system_prompt
            provider='compatible'; base_url="$endpoint/v1"; model='qwen3-4b'
            api_key_ref='lmstudio'; prompt_preset='plain'; llm_min_duration_seconds=0
            llm_output_limit='auto'; llm_reasoning='minimal'; llm_timeout_seconds=90
        }
    }
    $ai=$profiles[1].Clone()
    $ai.Remove('id')
    $ai.Remove('name')
    $ai.Remove('api_key_ref')
    $ai.profile_id=$ai.active_profile_id='prompt'
    $ai.profile_name=$profiles[1].name
    $ai.profiles=$profiles
    $ai.pipeline_mode='hybrid'
    $ai.llm_late_answer='off'
    $config=@{
        ai_processing=$ai; model='qwen3-asr-0.6b'; language='auto'; device='cpu'
        ui_language='en'; hotkey='f8'; recording_mode='push_to_talk'
        auto_paste=$true; paste_auto_submit=$false; onboarding_completed=$true
        debug_save_recordings=$false; telemetry_enabled=$false; auto_start=$false
        recording_limit_minutes=15; history_retention_days=1; trim_silence=$true
        text_formatting=@{
            enabled=$true; custom_words=@(); dictionary_sets=@(); dictionary_spellings=@(); enabled_presets=@()
        }
    }
    [IO.File]::WriteAllText($cfg,($config | ConvertTo-Json -Depth 8),[Text.UTF8Encoding]::new($false))
}

function Get-ActiveHotwordCount($settings){
    $formatting=$settings.text_formatting
    if(!$formatting){return 0}
    $words=@()
    if($formatting.enabled -ne $false){$words+=@($formatting.custom_words)}
    foreach($set in @($formatting.dictionary_sets)){
        if($set.enabled -ne $false){$words+=@($set.words)}
    }
    foreach($preset in @($formatting.enabled_presets)){
        if($preset -is [string]){$words+=$preset}
        elseif($preset.enabled -ne $false){$words+=@($preset.words)}
    }
    @($words | Where-Object {$_ -is [string] -and ![string]::IsNullOrWhiteSpace($_)} | Select-Object -Unique).Count
}
function Test-Hash($file,$expected){
    (Test-Path -LiteralPath $file -PathType Leaf) -and ((Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash -eq $expected)
}

function Install-Asset($item){
    $dest=Join-Path $root $item.path
    New-Item -ItemType Directory -Force -Path (Split-Path $dest) | Out-Null
    Write-Host "检查 $($item.path)"
    if(!(Test-Hash $dest $item.sha256)){
        $part="$dest.part"
        if(!(Test-Hash $part $item.sha256)){
            $options=@()
            if(!$env:HTTPS_PROXY -and !$env:ALL_PROXY){
                $uri=[uri]$item.url
                $proxy=[Net.WebRequest]::GetSystemWebProxy().GetProxy($uri)
                if($proxy -and $proxy -ne $uri){$options=@('--proxy',$proxy.AbsoluteUri)}
            }
            & curl.exe @options -fL --retry 3 -C - -o $part $item.url
            if($LASTEXITCODE){throw "下载中断，请重新运行 Install.cmd 续传。$part"}
        }
        if(!(Test-Hash $part $item.sha256)){throw "校验失败，请删除此临时文件后重试 $part"}
        Move-Item -LiteralPath $part -Destination $dest -Force
    }
    if($item.target){
        Expand-Archive -LiteralPath $dest -DestinationPath (Join-Path $root $item.target) -Force
    }
}

function Stop-Owned($path){
    $record="$path.pid"
    if(Test-Path -LiteralPath $record){
        $number=[int](Get-Content -LiteralPath $record -Raw)
        $process=Get-Process -Id $number -ErrorAction SilentlyContinue
        if($process -and $process.Path -eq $path){Stop-Process -InputObject $process}
        Remove-Item -LiteralPath $record
    }
}
if($Action -eq 'Stop'){
    Stop-Owned $app
    Stop-Owned $engine
    return
}
if($Action -eq 'Install'){
    if(Get-Process Sotto,llama-server -ErrorAction SilentlyContinue | Where-Object {$_.Path -in @($app,$engine)}){throw '请先运行 Stop.cmd'}
    foreach($asset in $assets){Install-Asset $asset}
    Write-FirstConfig
}
foreach($path in @($cfg,$app,$engine,$model,(Join-Path $root 'Sotto\portable.flag'))){
    if(!(Test-Path -LiteralPath $path)){throw "请先运行 Install.cmd，缺少 $path"}
}
if($Action -ne 'Start'){
    if($Action -eq 'Check'){
        foreach($a in $assets){
            if(!(Test-Hash (Join-Path $root $a.path) $a.sha256)){throw "校验失败 $($a.path)"}
        }
    }
    $settings=Get-Content -LiteralPath $cfg -Raw -Encoding UTF8 | ConvertFrom-Json
    if($settings.ai_processing.base_url -ne "$endpoint/v1"){throw '当前配置未指向本地模型，请检查 Sotto 设置'}
    if($settings.model -eq 'qwen3-asr-0.6b' -and $settings.language -eq 'zh'){
        Write-Warning 'Qwen3-ASR 固定中文时可能把静音识别为“系统”。建议将 Sotto 的识别语言改为自动。'
    }
    $hotwordCount=Get-ActiveHotwordCount $settings
    if($hotwordCount -ge 8){Write-Warning "当前启用了 $hotwordCount 个识别热词。大量常用词会偏置语音识别；静音误识别时先在 Sotto 的词库设置中停用宽泛词库，只保留少量必要专名。"}
    Write-Host '准备就绪。双击 Start.cmd 启动。'
    return
}
if(Get-Process Sotto -ErrorAction SilentlyContinue){throw '已有 Sotto 正在运行，请从托盘退出后再启动。'}
if([Net.NetworkInformation.IPGlobalProperties]::GetIPGlobalProperties().GetActiveTcpListeners().Port -contains 18765){
    throw '端口 18765 正在使用。如已启动过 RageType，请先运行 Stop.cmd。'
}
$layers=if($Cpu){'0'}else{'all'}
$log=Join-Path $root 'server.log'
$arguments="-m ""$model"" --alias qwen3-4b --host 127.0.0.1 --port 18765 -c 4096 -np 1 -ngl $layers"
Write-Host '正在加载本地模型…'
$server=Start-Process -FilePath $engine -ArgumentList $arguments -WorkingDirectory (Split-Path $engine) -WindowStyle Hidden -PassThru -RedirectStandardError $log
try {
    Set-Content -LiteralPath "$engine.pid" -Value $server.Id
    $ready=$false
    for($i=0;$i -lt 90;$i++){
        Start-Sleep -Seconds 1
        if($server.HasExited){throw "加载失败，请查看 $log 或尝试 Start-CPU.cmd"}
        try {
            $health=Invoke-RestMethod "$endpoint/health" -TimeoutSec 2
            if($health.status -eq 'ok'){$ready=$true;break}
        } catch {}
    }
    if(!$ready -or $server.HasExited){throw "模型未就绪，请查看 $log"}
    $ui=Start-Process -FilePath $app -WorkingDirectory (Split-Path $app) -PassThru
    Set-Content -LiteralPath "$app.pid" -Value $ui.Id
    Write-Host '点进输入框，按住 F8 说话，松手后等它粘贴。'
} catch {
    if(!$server.HasExited){$server.Kill()}
    throw
}
