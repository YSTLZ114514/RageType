import type { AppConfig } from '../stores/appStore'
import { LLM_DEFAULT_CONFIG } from './constants'
export const modes = [
  { value: 'custom_rage_proof', label: '原话校对' },
  { value: 'custom_rage_prompt', label: '提示词模式' },
  { value: 'custom_rage_pstack', label: '专业模式 · Reframe + Sharpen' },
]
export function modePatch(config: AppConfig, id: string): Partial<AppConfig> {
  const selected = config.custom_scenes.find((scene) => scene.id === id)
  if (!selected) return {}
  return {
    polish_enabled: true,
    polish_style: 'minimal',
    active_scene: {
      id,
      source: 'custom',
      name: selected.name,
      prompt_template: selected.prompt_template,
    },
  }
}
export function providerPatch(
  config: AppConfig,
  provider: AppConfig['llm_provider'],
): Partial<AppConfig> {
  const profiles = { ...config.llm_profiles }
  if (config.llm_base_url.trim() && config.llm_model.trim())
    profiles[config.llm_provider] = [config.llm_base_url, config.llm_model]
  const defaults = LLM_DEFAULT_CONFIG[provider]
  const [url, model] =
    provider === 'ollama'
      ? ['http://127.0.0.1:18766/v1', 'qwen3-4b']
      : (profiles[provider] ?? [defaults?.baseUrl ?? '', defaults?.model ?? ''])
  return {
    llm_profiles: profiles,
    llm_provider: provider,
    llm_base_url: url,
    llm_model: model,
    llm_api_key: '',
    local_voice_paused: false,
  }
}
