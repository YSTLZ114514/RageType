import { test, expect } from 'vitest'
import { useAppStore } from '../stores/appStore'
import { modes, modePatch, providerPatch } from './voiceModes'
test('roundtrips custom endpoints without copying keys', () => {
  const c = {
    ...useAppStore.getState().config,
    llm_provider: 'deepseek' as const,
    llm_model: 'my-model',
    llm_base_url: 'https://relay.invalid',
    llm_api_key: 'synthetic',
  }
  const local = { ...c, ...providerPatch(c, 'ollama') }
  expect(local.llm_model).toBe('qwen3-4b')
  expect(local.llm_api_key).toBe('')
  expect(JSON.stringify(local.llm_profiles)).not.toContain('synthetic')
  const cloud = providerPatch(JSON.parse(JSON.stringify(local)), 'deepseek')
  expect(cloud.llm_base_url).toBe(c.llm_base_url)
  expect(cloud.llm_model).toBe(c.llm_model)
})
test('all three modes map to custom scenes', () => {
  const c = {
    ...useAppStore.getState().config,
    custom_scenes: modes.map((m) => ({
      id: m.value,
      name: m.label,
      description: '',
      prompt_template: 'test',
      created_at: '',
      updated_at: '',
    })),
  }
  for (const m of modes) expect(modePatch(c, m.value).active_scene?.id).toBe(m.value)
})
