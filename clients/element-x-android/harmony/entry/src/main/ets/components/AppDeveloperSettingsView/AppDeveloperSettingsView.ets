import { AppDeveloperSettingsState, FeatureUiModel } from './AppDeveloperSettingsViewModels'
import { ElementHorizontalDivider } from '../HorizontalDivider/HorizontalDivider'
import { ElementListItem } from '../ListItem/ListItem'
import { pasteboard } from '@kit.BasicServicesKit'

@ComponentV2
export struct ElementAppDeveloperSettingsView {
  @Param state?: AppDeveloperSettingsState = undefined
  // TODO(data-layer) Bind debug settings to the session presenter.
  @Local developerMode: boolean = false
  @Local activeFeatures: string[] = []
  @Local packs: string[] = []
  @Local level: string = 'INFO'
  @Local baseUrl: string = ''
  @Local shake: boolean = false
  @Local threshold: number = 0.5

  aboutToAppear(): void {
    this.developerMode = this.state?.isDeveloperModeEnabled ?? false
    this.activeFeatures = this.state?.features.filter((f: FeatureUiModel) => f.isEnabled).map((f: FeatureUiModel) => f.key) ?? []
    this.shake = this.state?.rageshakeState?.isEnabled ?? false
    this.threshold = this.state?.rageshakeState?.sensitivity ?? 0.5
    this.level = this.state?.tracingLogLevel?.toString() ?? 'INFO'
    this.packs = this.state?.tracingLogPacks?.map((p: Object) => p.toString()) ?? []
  }

  private copy(value: string): void {
    pasteboard.getSystemPasteboard().setData(pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, value))
      .then(() => this.getUIContext().getPromptAction().showToast({ message: $r('app.string.common_copied_to_clipboard') }))
  }

  @Builder
  heading(name: Resource) {
    ElementHorizontalDivider()
    Text(name).fontColor($r('app.color.compound_text_secondary')).fontSize(14).padding(16)
  }

  @Builder
  option(name: ResourceStr, detail: ResourceStr, read: () => boolean, change: (value: boolean) => void) {
    Row({ space: 16 }) {
      Column({ space: 4 }) {
        Text(name).fontSize(16).fontColor($r('app.color.compound_text_primary'))
        if (detail) { Text(detail).fontSize(14).fontColor($r('app.color.compound_text_secondary')) }
      }.layoutWeight(1).alignItems(HorizontalAlign.Start)
      Toggle({ type: ToggleType.Switch, isOn: read() }).onChange(change)
    }.width('100%').padding(16).onClick(() => change(!read()))
  }

  build() {
    Column() {
      this.option($r('app.string.action_view_source'), $r('app.string.screen_advanced_settings_view_source_description'),
        () => this.developerMode, (checked: boolean) => { this.developerMode = checked })
      this.heading($r('app.string.settings_debug_flags'))
      ForEach(this.state?.features ?? [], (feature: FeatureUiModel) => {
        this.option(feature.title, feature.description ?? '', () => this.activeFeatures.includes(feature.key), (value: boolean) => {
          this.activeFeatures = value ? this.activeFeatures.concat([feature.key]) : this.activeFeatures.filter((k: string) => k !== feature.key)
        })
      }, (feature: FeatureUiModel) => JSON.stringify(feature))
      this.heading($r('app.string.settings_debug_call'))
      Column({ space: 4 }) {
        Text($r('app.string.screen_advanced_settings_element_call_base_url'))
        TextInput({ text: this.baseUrl, placeholder: $r('app.string.settings_debug_url') }).onChange((v: string) => { this.baseUrl = v })
        if (!this.baseUrl) {
          Text($r('app.string.screen_advanced_settings_element_call_base_url_description')).fontSize(14)
        } else if (!this.baseUrl.startsWith('https://')) {
          Text($r('app.string.screen_advanced_settings_element_call_base_url_validation_error')).fontColor($r('app.color.compound_text_critical_primary'))
        }
      }.alignItems(HorizontalAlign.Start).padding(16)
      this.heading($r('app.string.settings_debug_rust'))
      Row() {
        Column() {
          Text($r('app.string.settings_debug_level'))
          Text($r('app.string.settings_debug_reboot')).fontSize(14)
        }.layoutWeight(1).alignItems(HorizontalAlign.Start)
        Select([{ value: 'ERROR' }, { value: 'WARN' }, { value: 'INFO' }, { value: 'DEBUG' }, { value: 'TRACE' }])
          .value(this.level).onSelect((index: number, item?: string) => { this.level = item ?? this.level })
      }.width('100%').padding(16)
      this.heading($r('app.string.settings_debug_trace'))
      Text($r('app.string.settings_debug_reboot')).padding({ left: 16, bottom: 8, right: 16 })
      this.option($r('app.string.settings_debug_cache'), '', () => this.packs.includes('cache'), (value: boolean) => {
        this.packs = value ? this.packs.concat(['cache']) : this.packs.filter((p: string) => p !== 'cache')
      })
      this.option($r('app.string.settings_debug_queue'), '', () => this.packs.includes('queue'), (value: boolean) => {
        this.packs = value ? this.packs.concat(['queue']) : this.packs.filter((p: string) => p !== 'queue')
      })
      this.option($r('app.string.settings_debug_timeline'), '', () => this.packs.includes('timeline'), (value: boolean) => {
        this.packs = value ? this.packs.concat(['timeline']) : this.packs.filter((p: string) => p !== 'timeline')
      })
      this.option($r('app.string.settings_debug_notification'), '', () => this.packs.includes('notification'), (value: boolean) => {
        this.packs = value ? this.packs.concat(['notification']) : this.packs.filter((p: string) => p !== 'notification')
      })
      this.option($r('app.string.settings_debug_sync'), '', () => this.packs.includes('sync'), (value: boolean) => {
        this.packs = value ? this.packs.concat(['sync']) : this.packs.filter((p: string) => p !== 'sync')
      })
      this.option($r('app.string.settings_debug_events'), '', () => this.packs.includes('events'), (value: boolean) => {
        this.packs = value ? this.packs.concat(['events']) : this.packs.filter((p: string) => p !== 'events')
      })
      if (this.state?.rageshakeState?.isFeatureEnabled && this.state?.rageshakeState?.isSupported) {
        this.heading($r('app.string.settings_rageshake'))
        this.option($r('app.string.preference_rageshake'), '', () => this.shake, (checked: boolean) => { this.shake = checked })
        if (this.shake) {
          Text($r('app.string.settings_rageshake_detection_threshold')).padding(16)
          Slider({ min: 0, max: 1, value: this.threshold, step: 0.01 }).onChange((v: number) => { this.threshold = v })
        }
      }
      this.heading($r('app.string.settings_debug_crash'))
      ElementListItem({ uiOnClick: () => {
        // TODO(data-layer) Debug crash test is simulated in the UI migration.
        this.getUIContext().getPromptAction().showToast({ message: $r('app.string.settings_debug_test') })
      } }) { Text($r('app.string.settings_debug_test')) }
      this.heading($r('app.string.settings_debug_git'))
      ElementListItem({ uiOnClick: () => this.copy(this.state?.gitBranch ?? '') }) {
        Text($r('app.string.settings_debug_branch'))
        Text(this.state?.gitBranch ?? '').fontSize(14)
      }
      ElementListItem({ uiOnClick: () => this.copy(this.state?.gitSha ?? '') }) {
        Text($r('app.string.settings_debug_sha'))
        Text(this.state?.gitSha ?? '').fontSize(14)
      }
    }.width('100%').alignItems(HorizontalAlign.Start)
  }
}
