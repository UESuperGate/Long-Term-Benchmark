import { common } from '@kit.AbilityKit'
import { preferences } from '@kit.ArkData'
import { VisualListItemData } from '../../components/VisualList/VisualListModels'

@ObservedV2
export class AnalyticsOptInPageViewModel {
  // This build has an empty URL_POLICY, so no policy link is offered.
  @Trace policyLink: string = ''
  private didAskUserConsent: boolean = false
  private completing: boolean = false

  readonly items: VisualListItemData[] = [
    { message: $r('app.string.screen_analytics_prompt_data_usage'), iconVector: $r('app.media.ic_compound_check_circle') },
    { message: $r('app.string.screen_analytics_prompt_third_party_sharing'), iconVector: $r('app.media.ic_compound_check_circle') },
    { message: $r('app.string.screen_analytics_prompt_settings'), iconVector: $r('app.media.ic_compound_check_circle') }
  ]

  openPolicy(context: common.UIAbilityContext): void {
    if (this.policyLink.length > 0) {
      context.startAbility({
        action: 'ohos.want.action.viewData',
        entities: ['entity.system.browsable'],
        uri: this.policyLink
      }).catch(() => {
        console.warn('Unable to open analytics policy')
      })
    }
  }

  async complete(enabled: boolean, stack: NavPathStack, context: common.UIAbilityContext): Promise<void> {
    if (this.completing || this.didAskUserConsent) {
      return
    }
    this.completing = true
    try {
      const store = await preferences.getPreferences(context, 'vector_analytics')
      await store.put('user_consent', enabled)
      await store.flush()
      await store.put('did_ask_user_consent', true)
      await store.flush()
      this.didAskUserConsent = true
      stack.clear()
      stack.pushPathByName('HomePage', undefined)
    } catch (error) {
      console.error(`Could not persist analytics consent: ${String(error)}`)
    } finally {
      this.completing = false
    }
  }

  async skipWhenAnswered(stack: NavPathStack, context: common.UIAbilityContext): Promise<void> {
    try {
      const store = await preferences.getPreferences(context, 'vector_analytics')
      const asked = await store.get('did_ask_user_consent', false)
      if (asked === true) {
        this.didAskUserConsent = true
        stack.clear()
        stack.pushPathByName('HomePage', undefined)
      }
    } catch (error) {
      console.error(`Could not read analytics consent: ${String(error)}`)
    }
  }
}
