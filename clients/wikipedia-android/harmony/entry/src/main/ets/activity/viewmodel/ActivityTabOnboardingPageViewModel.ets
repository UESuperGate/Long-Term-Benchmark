import { OnboardingItem } from '../../configuration/components/OnboardingListItem/OnboardingListItem'
import { preferences } from '@kit.ArkData'
import { common } from '@kit.AbilityKit'

@ObservedV2
export class ActivityTabOnboardingPageViewModel {
  @Trace items: OnboardingItem[] = [
    {
      icon: $r('app.media.ic_newsstand_24'),
      title: $r('app.string.activity_tab_onboarding_reading_patterns_title'),
      subTitle: $r('app.string.activity_tab_onboarding_reading_patterns_message')
    },
    {
      icon: $r('app.media.ic_mode_edit_white_24dp'),
      title: $r('app.string.activity_tab_onboarding_impact_title'),
      subTitle: $r('app.string.activity_tab_onboarding_impact_message')
    },
    {
      icon: $r('app.media.ic_outline_stadia_controller_24'),
      title: $r('app.string.activity_tab_onboarding_engage_title'),
      subTitle: $r('app.string.activity_tab_onboarding_engage_message')
    },
    {
      icon: $r('app.media.ic_outline_lock_24'),
      title: $r('app.string.activity_tab_onboarding_stay_in_control_title'),
      subTitle: $r('app.string.activity_tab_onboarding_stay_in_control_message')
    }
  ]

  markShown(context: common.UIAbilityContext): void {
    const prefs = preferences.getPreferencesSync(context, { name: 'org.wikipedia.alpha_preferences' })
    prefs.putSync('activityTabOnboardingShown', true)
    prefs.flush()
  }
}
