import { preferences } from '@kit.ArkData'
import { common } from '@kit.AbilityKit'
import { SecureCookieStore } from './SecureCookieStore'

// The Android default preference file is org.wikipedia.alpha_preferences.
export class CommunityPreferences {
  private static store?: preferences.Preferences

  static async open(context: common.Context): Promise<preferences.Preferences> {
    if (!CommunityPreferences.store) {
      CommunityPreferences.store = await preferences.getPreferences(context, 'org.wikipedia.alpha_preferences')
    }
    return CommunityPreferences.store
  }

  static async strings(context: common.Context, key: string, defaults: string[]): Promise<string[]> {
    const raw = await (await CommunityPreferences.open(context)).get(key, '') as string
    if (!raw) return defaults.slice()
    try {
      const decoded = JSON.parse(raw) as string[]
      return Array.isArray(decoded) ? decoded.filter((value: string) => typeof value === 'string') : defaults.slice()
    } catch (_) {
      return defaults.slice()
    }
  }

  static async saveStrings(context: common.Context, key: string, values: string[]): Promise<void> {
    const store = await CommunityPreferences.open(context)
    await store.put(key, JSON.stringify(values))
    await store.flush()
  }

  static async boolean(context: common.Context, key: string): Promise<boolean> {
    return await (await CommunityPreferences.open(context)).get(key, false) as boolean
  }

  static async saveBoolean(context: common.Context, key: string, value: boolean): Promise<void> {
    const store = await CommunityPreferences.open(context)
    await store.put(key, value)
    await store.flush()
  }

  static async languages(context: common.Context, fallback: string[]): Promise<string[]> {
    const value = await (await CommunityPreferences.open(context)).get('languageApp', '') as string
    const selected = value.split(',').map((code: string) => code.trim()).filter((code: string) => !!code)
    return selected.length ? selected : fallback
  }

  static async installationId(context: common.Context): Promise<string> {
    const store = await CommunityPreferences.open(context)
    let value = await store.get('readingAppInstallID', '') as string
    if (!value) {
      value = 'xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx'.replace(/[xy]/g, (digit: string) => {
        const number = Math.floor(Math.random() * 16)
        return (digit === 'x' ? number : (number & 3) | 8).toString(16)
      })
      await store.put('readingAppInstallID', value)
      await store.flush()
    }
    return value
  }

  static async cookieHeader(context: common.Context, authority: string): Promise<string> {
    await SecureCookieStore.open(context as common.UIAbilityContext)
    return SecureCookieStore.cookieHeader(authority)
  }

  static async clearNotificationCache(context: common.Context): Promise<void> {
    const store = await CommunityPreferences.open(context)
    await store.delete('g9_notification_cache')
    await store.flush()
  }
}
