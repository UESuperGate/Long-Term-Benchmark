import { preferences } from '@kit.ArkData'
import { common } from '@kit.AbilityKit'
import { mainShell } from '../../launch/MainShell'

@ObservedV2
export class ReadingChallengeOnboardingPageViewModel {
  private prefs?: preferences.Preferences
  @Trace isLoggedIn: boolean = false
  @Trace showLoginDialog: boolean = false

  @Trace startDate: string = ''
  @Trace endDate: string = ''

  init(context: common.UIAbilityContext): void {
    this.prefs = preferences.getPreferencesSync(context, { name: 'org.wikipedia.alpha_preferences' })
    this.isLoggedIn = !!mainShell.accountName
    const start = String(this.prefs.getSync('readingChallengeStartDate', '2026-05-11'))
    const end = String(this.prefs.getSync('readingChallengeEndDate', '2026-06-18'))
    this.startDate = new Date(start || '2026-05-11').toLocaleDateString(undefined, { day: 'numeric', month: 'long' })
    this.endDate = new Date(end || '2026-06-18').toLocaleDateString(undefined, { day: 'numeric', month: 'long' })
    this.prefs.putSync('readingChallengeOnboardingShown', true)
    this.prefs.flush()
  }

  join(): boolean {
    if (!this.isLoggedIn) {
      this.showLoginDialog = true
      return false
    }
    const today = new Date()
    const date = String(today.getFullYear()) + '-' + String(today.getMonth() + 1).padStart(2, '0') +
      '-' + String(today.getDate()).padStart(2, '0')
    this.prefs?.putSync('readingChallengeEnrolled', true)
    this.prefs?.putSync('readingChallengeEnrollmentDate', date)
    this.prefs?.flush()
    return true
  }
}
