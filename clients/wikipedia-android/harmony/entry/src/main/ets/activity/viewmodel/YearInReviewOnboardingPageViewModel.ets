import { common } from '@kit.AbilityKit'
import { preferences } from '@kit.ArkData'
import { mainShell } from '../../launch/MainShell'

interface EntryReadingStats { visitedDaysCount?: number; articlesReadCount?: number }
interface EntryYearStats { readingStats?: EntryReadingStats }

@ObservedV2
export class YearInReviewOnboardingPageViewModel {
  @Trace state: string = 'success'
  @Trace isLoggedIn: boolean = false
  @Trace isDataRich: boolean = false
  @Trace visitedDaysCount: number = 0

  load(context: common.UIAbilityContext): void {
    this.state = 'loading'
    try {
      const prefs = preferences.getPreferencesSync(context, { name: 'org.wikipedia.alpha_preferences' })
      const cached = JSON.parse(String(prefs.getSync('yirCachedStats', '{}'))) as Record<string, EntryYearStats>
      const reading = cached['2026']?.readingStats
      this.visitedDaysCount = reading?.visitedDaysCount ?? 0
      this.isDataRich = (reading?.articlesReadCount ?? 0) >= 3
      this.isLoggedIn = !!mainShell.accountName
      this.state = 'success'
    } catch (error) { this.state = 'error' }
  }

  markVisited(context: common.UIAbilityContext): void {
    const prefs = preferences.getPreferencesSync(context, { name: 'org.wikipedia.alpha_preferences' })
    prefs.putSync('yearInReviewVisited2026', true)
    prefs.flush()
  }

  loginSucceeded(context: common.UIAbilityContext): void {
    this.isLoggedIn = true
    const prefs = preferences.getPreferencesSync(context, { name: 'org.wikipedia.alpha_preferences' })
    prefs.deleteSync('yirCachedStats')
    prefs.flush()
  }
}
