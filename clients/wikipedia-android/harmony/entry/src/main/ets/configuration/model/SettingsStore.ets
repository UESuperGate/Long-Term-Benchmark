import { preferences } from '@kit.ArkData'
import { common } from '@kit.AbilityKit'

// The Android default preference file is shared by the settings screens. Keep
// a single file and use the source preference keys so child pages see changes.
export class SettingsStore {
  private static instance?: preferences.Preferences

  static open(context: common.UIAbilityContext): preferences.Preferences {
    if (!SettingsStore.instance) {
      SettingsStore.instance = preferences.getPreferencesSync(context, { name: 'org.wikipedia.alpha_preferences' })
    }
    return SettingsStore.instance
  }

  static readBoolean(context: common.UIAbilityContext, key: string, fallback: boolean): boolean {
    return SettingsStore.open(context).getSync(key, fallback) as boolean
  }

  static readString(context: common.UIAbilityContext, key: string, fallback: string = ''): string {
    return SettingsStore.open(context).getSync(key, fallback) as string
  }

  static readNumber(context: common.UIAbilityContext, key: string, fallback: number = 0): number {
    return SettingsStore.open(context).getSync(key, fallback) as number
  }

  static write(context: common.UIAbilityContext, key: string, value: string | number | boolean): void {
    const store = SettingsStore.open(context)
    store.putSync(key, value)
    store.flush()
  }
}
