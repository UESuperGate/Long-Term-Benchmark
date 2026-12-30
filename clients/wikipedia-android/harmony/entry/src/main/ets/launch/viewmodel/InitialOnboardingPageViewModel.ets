import { RoutePayload } from '../RoutePayload'
import { i18n } from '@kit.LocalizationKit'
import { common } from '@kit.AbilityKit'
import { SettingsStore } from '../../configuration/model/SettingsStore'

@ObservedV2
export class InitialOnboardingPageViewModel {
  @Trace step: number = 0
  @Trace languages: string[] = []
  private context?: common.UIAbilityContext

  constructor() {
    const preferred = i18n.System.getPreferredLanguageList()
    this.languages = (preferred.length ? preferred : [i18n.System.getSystemLanguage()])
      .map((locale: string) => locale.split('-')[0])
  }

  load(context: common.UIAbilityContext): void {
    this.context = context
    const saved = SettingsStore.readString(context, 'languageApp')
    if (saved) this.languages = saved.split(',').filter((code: string) => !!code)
  }

  displayName(code: string): string {
    return i18n.System.getDisplayLanguage(code, i18n.System.getSystemLanguage(), true) || code
  }

  editLanguages(stack: NavPathStack): void {
    const codes = this.languages.slice()
    stack.pushPathByName('WikipediaLanguagesPage', { invokeSource: 'ONBOARDING_DIALOG', appLanguageCodes: codes } as RoutePayload,
      () => {
        if (codes.length > 0) {
          this.languages = codes.slice()
          if (this.context) SettingsStore.write(this.context, 'homeLanguageCode', codes[0])
        }
      })
  }

  next(stack: NavPathStack): void {
    if (this.step < 2) {
      this.step++
      return
    }
    if (this.context) {
      SettingsStore.write(this.context, 'initialOnboardingEnabled', false)
      SettingsStore.write(this.context, 'exploreFeedUpdatePromptShown', true)
    }
    stack.pop(false)
  }

  visit(context: common.UIAbilityContext, link: string): void {
    let url = $r('app.string.about_wikipedia_url')
    if (link.includes('#privacy')) {
      url = $r('app.string.privacy_policy_url')
    } else if (link.includes('#termsOfUse')) {
      url = $r('app.string.terms_of_use_url')
    } else if (link !== 'about') {
      return
    }
    context.startAbility({
      action: 'ohos.want.action.viewData',
      entities: ['entity.system.browsable'],
      uri: context.resourceManager.getStringSync(url.id)
    }).catch(() => console.warn('Unable to open onboarding link'))
  }
}
