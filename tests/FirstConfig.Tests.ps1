$ErrorActionPreference = 'Stop'
$source = Split-Path -Parent $PSScriptRoot
$parent = (Resolve-Path -LiteralPath ([IO.Path]::GetTempPath())).Path
$testDir = Join-Path $parent ('RageType-test-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $testDir | Out-Null
try {
    # Exercise the real install/check paths with no downloads or executable assets.
    foreach ($file in 'RageType.ps1','prompts.json') {
        Copy-Item -LiteralPath (Join-Path $source $file) -Destination $testDir
    }
    Set-Content -LiteralPath (Join-Path $testDir 'assets.json') -Value '[]' -Encoding ASCII
    foreach ($file in 'Sotto\Sotto.exe','Sotto\portable.flag','Engine\llama-server.exe','Engine\qwen.gguf') {
        New-Item -ItemType File -Path (Join-Path $testDir "runtime\$file") -Force | Out-Null
    }
    $data = New-Item -ItemType Directory -Path (Join-Path $testDir 'runtime\Sotto\data')
    $cfg = Join-Path $data.FullName 'config.json'
    $script = Join-Path $testDir 'RageType.ps1'
    & $script -Action Install
    $c = Get-Content -LiteralPath $cfg -Raw -Encoding UTF8 | ConvertFrom-Json
    if ($c.model -ne 'qwen3-asr-0.6b' -or $c.language -ne 'auto') { throw 'Expected Qwen3-ASR with auto language.' }
    if ($c.hotkey -ne 'f8' -or $c.recording_mode -ne 'push_to_talk') { throw 'Expected push-to-talk F8.' }
    if ($c.auto_paste -ne $true -or $c.paste_auto_submit -ne $false) { throw 'Expected paste without submit.' }
    foreach ($key in 'custom_words','dictionary_sets','enabled_presets') {
        if (@($c.text_formatting.$key).Count -ne 0) { throw "Nonempty hotword source: $key" }
    }
    $c.language = 'zh'
    $c.hotkey = 'f9'
    $c | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $cfg -Encoding UTF8
    $before = (Get-FileHash -LiteralPath $cfg).Hash
    & $script -Action Install 3>$null
    $warnings = @(& $script -Action Check 3>&1 | Where-Object { $_ -is [Management.Automation.WarningRecord] })
    if ($warnings.Count -ne 1) { throw 'Expected a warning for fixed Chinese.' }
    if ((Get-FileHash -LiteralPath $cfg).Hash -ne $before) { throw 'Existing config overwritten.' }
    'First config tests: PASS'
} finally {
    $resolved = (Resolve-Path -LiteralPath $testDir).Path
    if ($resolved -eq $testDir -and (Split-Path -Parent $resolved) -eq $parent -and (Split-Path -Leaf $resolved) -match '^RageType-test-[a-f0-9]{32}$') {
        Remove-Item -LiteralPath $resolved -Force -Recurse
    }
}
