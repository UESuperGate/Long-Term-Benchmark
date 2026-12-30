import { bundleManager } from '@kit.AbilityKit'
import { common } from '@kit.AbilityKit'
import { SettingsStore } from '../model/SettingsStore'

export interface AboutCredit {
  title: ResourceStr
  url: string
  asset: string
  comma: boolean
}

@ObservedV2
export class AboutPageViewModel {
  @Trace versionName: string = ''
  @Trace developerSettingsEnabled: boolean = false
  @Trace secretClickCount: number = 0
  private context?: common.UIAbilityContext
  @Trace credits: AboutCredit[] = [
    { title: $r('app.string.about_credit_balloon'), url: 'https://github.com/skydoves/Balloon/blob/main/LICENSE/', asset: 'licenses/Balloon', comma: true },
    { title: $r('app.string.about_credit_commons_lang'), url: 'https://www.apache.org/licenses/', asset: 'licenses/CommonsLang3', comma: true },
    { title: $r('app.string.about_credit_jsoup'), url: 'https://github.com/jhy/jsoup', asset: 'licenses/jsoup', comma: true },
    { title: $r('app.string.about_credit_okhttp'), url: 'https://square.github.io/okhttp/', asset: 'licenses/OkHttp', comma: true },
    { title: $r('app.string.about_credit_retrofit'), url: 'https://square.github.io/retrofit/', asset: 'licenses/Retrofit', comma: false }
  ]

  loadVersion(context: common.UIAbilityContext): void {
    this.context = context
    this.developerSettingsEnabled = SettingsStore.readBoolean(context, 'showDeveloperSettings', false)
    try {
      this.versionName = bundleManager.getBundleInfoForSelfSync(bundleManager.BundleFlag.GET_BUNDLE_INFO_DEFAULT).versionName
    } catch (_) {
      this.versionName = ''
    }
  }

  clickLogo(): ResourceStr | undefined {
    this.secretClickCount++
    if (this.secretClickCount !== 7) return undefined
    if (this.developerSettingsEnabled) return $r('app.string.show_developer_settings_already_enabled')
    this.developerSettingsEnabled = true
    if (this.context) SettingsStore.write(this.context, 'showDeveloperSettings', true)
    return $r('app.string.show_developer_settings_enabled')
  }
}
