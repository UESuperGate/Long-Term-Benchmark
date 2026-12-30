import { common } from '@kit.AbilityKit'
import { preferences } from '@kit.ArkData'
import { LocationDistancePreferences } from '../model/LocationSettingsPage/LocationSettingsParams'

const STORE = 'elementx_preferences'
const KEY = 'liveLocationMinimumDistanceUpdate'

export class AppLocationDistancePreferences implements LocationDistancePreferences {
  private storePromise: Promise<preferences.Preferences>

  constructor(context: common.UIAbilityContext) {
    this.storePromise = preferences.getPreferences(context, STORE)
  }

  subscribe(onValue: (meters: number) => void): () => void {
    let active = true
    let store: preferences.Preferences | undefined
    const changed = (key: string): void => {
      if (key === KEY && store && active) {
        void store.get(KEY, 10).then((value: preferences.ValueType) => {
          if (active && typeof value === 'number') onValue(value)
        }).catch(() => { /* The page keeps its last visible value. */ })
      }
    }
    void this.storePromise.then(async (opened: preferences.Preferences) => {
      if (!active) return
      store = opened
      const value = await opened.get(KEY, 10)
      if (active && typeof value === 'number') onValue(value)
      if (active) opened.on('change', changed)
    }).catch(() => { /* Android keeps the default when preferences cannot be read. */ })
    return (): void => {
      active = false
      store?.off('change', changed)
    }
  }

  async setLiveLocationMinimumDistanceInMetersUpdate(meters: number): Promise<void> {
    const store = await this.storePromise
    await store.put(KEY, meters)
    await store.flush()
  }
}
