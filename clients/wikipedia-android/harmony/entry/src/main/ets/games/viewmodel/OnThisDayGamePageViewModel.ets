import { preferences } from '@kit.ArkData'
import { common } from '@kit.AbilityKit'

@ObservedV2
export class OnThisDayGamePageViewModel {
  @Trace soundOn: boolean = true
  @Trace notificationState: string = 'NO_INTERACTED'
  @Trace gameEnded: boolean = false
  @Trace dateText: string = ''
  @Trace showDate: boolean = false
  @Trace invokeSource: string = ''
  private prefs?: preferences.Preferences

  initialize(gameStatus: number, invokeSource: string, context: common.UIAbilityContext): void {
    this.gameEnded = gameStatus === 1
    this.invokeSource = invokeSource
    this.showDate = false
    this.dateText = ''
    this.prefs = preferences.getPreferencesSync(context, { name: 'wiki_game' })
    this.soundOn = this.prefs.getSync('preference_key_otd_sound_on', true) as boolean
    this.notificationState = this.prefs.getSync('preference_key_otd_notification_state', 'NO_INTERACTED') as string
  }

  toggleSound(): void {
    this.soundOn = !this.soundOn
    this.prefs?.putSync('preference_key_otd_sound_on', this.soundOn)
    this.prefs?.flushSync()
  }

  setNotificationEnabled(enabled: boolean): void {
    this.notificationState = enabled ? 'ENABLED' : 'DISABLED'
    this.persistNotificationState()
  }

  restoreNotificationState(state: string): void {
    this.notificationState = state
    this.persistNotificationState()
  }

  private persistNotificationState(): void {
    this.prefs?.putSync('preference_key_otd_notification_state', this.notificationState)
    this.prefs?.flushSync()
  }
}

export const onThisDayGameChrome = new OnThisDayGamePageViewModel()
