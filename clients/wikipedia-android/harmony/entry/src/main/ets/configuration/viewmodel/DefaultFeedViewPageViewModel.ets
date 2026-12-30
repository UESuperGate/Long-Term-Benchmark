import { preferences } from '@kit.ArkData'
import { common } from '@kit.AbilityKit'

export type DefaultFeedView = 'COMMUNITY' | 'PERSONALIZED'

@ObservedV2
export class DefaultFeedViewPageViewModel {
  @Trace selection: DefaultFeedView = 'COMMUNITY'
  @Trace confirmMessageShown: boolean = false
  private prefs?: preferences.Preferences

  load(context: common.UIAbilityContext): void {
    this.prefs = preferences.getPreferencesSync(context, { name: 'org.wikipedia.alpha_preferences' })
    const saved = this.prefs.getSync('exploreFeedPreferenceSelection', 'COMMUNITY') as string
    this.selection = saved === 'PERSONALIZED' ? 'PERSONALIZED' : 'COMMUNITY'
  }

  select(value: DefaultFeedView): boolean {
    this.selection = value
    this.prefs?.putSync('exploreFeedPreferenceSelection', value)
    this.prefs?.flushSync()
    if (!this.confirmMessageShown) {
      this.confirmMessageShown = true
      return true
    }
    return false
  }
}
