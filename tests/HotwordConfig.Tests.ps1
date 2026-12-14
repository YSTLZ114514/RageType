$ErrorActionPreference = 'Stop'
$scriptPath = Join-Path $PSScriptRoot '..\RageType.ps1'
$tokens = $null
$errors = $null
$ast = [Management.Automation.Language.Parser]::ParseFile((Resolve-Path $scriptPath), [ref]$tokens, [ref]$errors)
if ($errors.Count) { throw ($errors | Out-String) }
$function = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Get-ActiveHotwordCount' }, $true)
. ([scriptblock]::Create($function.Extent.Text))

$settings = [pscustomobject]@{ text_formatting = [pscustomobject]@{
    enabled = $true
    custom_words = @('Codex')
    dictionary_sets = @(
        [pscustomobject]@{ enabled = $true; words = @('GitHub', 'API', 'GitHub') },
        [pscustomobject]@{ enabled = $false; words = @('Disabled term') }
    )
    enabled_presets = @([pscustomobject]@{ enabled = $true; words = @('Sotto') })
} }
if ((Get-ActiveHotwordCount $settings) -ne 4) { throw 'Enabled words must be counted once; disabled sets must be ignored.' }

$emptyDefaults = [pscustomobject]@{ text_formatting = [pscustomobject]@{
    enabled = $true; custom_words = @(); dictionary_sets = @(); dictionary_spellings = @(); enabled_presets = @()
} }
if ((Get-ActiveHotwordCount $emptyDefaults) -ne 0) { throw 'Fresh defaults must not activate hotwords.' }

$formattingOff = [pscustomobject]@{ text_formatting = [pscustomobject]@{
    enabled = $false; custom_words = @('Ignored'); dictionary_sets = @(); enabled_presets = @()
} }
if ((Get-ActiveHotwordCount $formattingOff) -ne 0) { throw 'Disabled text formatting must not contribute hotwords.' }

'Hotword config tests: PASS'
