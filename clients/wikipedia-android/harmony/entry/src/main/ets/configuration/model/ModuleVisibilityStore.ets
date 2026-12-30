import { common } from '@kit.AbilityKit'
import { SettingsStore } from './SettingsStore'

// Mirrors SettingsRepository's home_hidden_modules set across feed and settings pages.
export class ModuleVisibilityStore {
  static read(context: common.UIAbilityContext): string[] {
    const raw = SettingsStore.readString(context, 'home_hidden_modules', '[]')
    try {
      const values = JSON.parse(raw) as string[]
      return Array.isArray(values) ? values.filter((value: string) => typeof value === 'string') : []
    } catch (_) {
      return []
    }
  }

  static write(context: common.UIAbilityContext, values: string[]): void {
    SettingsStore.write(context, 'home_hidden_modules', JSON.stringify(values))
  }
}
