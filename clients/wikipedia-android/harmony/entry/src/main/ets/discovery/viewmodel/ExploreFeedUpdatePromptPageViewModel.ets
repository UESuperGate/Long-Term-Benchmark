import { OnboardingItem } from '../../configuration/components/OnboardingListItem/OnboardingListItem'
import { preferences } from '@kit.ArkData'
import { common } from '@kit.AbilityKit'

@ObservedV2
export class ExploreFeedUpdatePromptPageViewModel {
  @Trace items: OnboardingItem[] = [
    {
      icon: $r('app.media.ic_home_24dp'),
      title: $r('app.string.explore_feed_new_update_prompt_new_name_title'),
      subTitle: $r('app.string.explore_feed_new_update_prompt_new_name_description')
    },
    {
      icon: $r('app.media.ic_split_scene_24dp'),
      title: $r('app.string.explore_feed_new_update_prompt_two_ways_title'),
      subTitle: $r('app.string.explore_feed_new_update_prompt_two_ways_description')
    },
    {
      icon: $r('app.media.ic_baseline_tune_24'),
      title: $r('app.string.explore_feed_new_update_prompt_control_title'),
      subTitle: $r('app.string.explore_feed_new_update_prompt_control_description')
    },
    {
      icon: $r('app.media.ic_public_24dp'),
      title: $r('app.string.explore_feed_new_update_prompt_language_title'),
      subTitle: $r('app.string.explore_feed_new_update_prompt_language_description')
    }
  ]

  markShown(context: common.UIAbilityContext): void {
    const prefs = preferences.getPreferencesSync(context, { name: 'org.wikipedia.alpha_preferences' })
    prefs.putSync('exploreFeedUpdatePromptShown', true)
    prefs.flushSync()
  }
}
