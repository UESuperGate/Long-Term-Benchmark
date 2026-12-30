import { ElementPreferencePage } from '../components/PreferencePage/PreferencePage'
import { elementTheme } from '../components/ElementTheme'
import { LocationSettingsParams } from './model/LocationSettingsPage/LocationSettingsParams'
import { LocationSettingsPageViewModel } from './viewmodel/LocationSettingsPageViewModel'
import { AppLocationDistancePreferences } from './viewmodel/AppLocationDistancePreferences'
import { common, abilityAccessCtrl } from '@kit.AbilityKit'

@Builder
export function LocationSettingsPageBuilder() { LocationSettingsPage() }

@ComponentV2
export struct LocationSettingsPage {
  private pathStack: NavPathStack = new NavPathStack()
  private onOpenAppSettingsClick?: () => void
  @Local vm: LocationSettingsPageViewModel = new LocationSettingsPageViewModel()

  aboutToDisappear(): void { this.vm.dispose() }

  private str(id: Resource): string {
    return this.getUIContext().getHostContext()?.resourceManager.getStringSync(id.id) ?? ''
  }
  private distanceLabel(): string {
    const res = $r('app.plural.screen_advanced_settings_live_location_update_distance')
    const value = this.vm.sliderValue
    const format = this.getUIContext().getHostContext()?.resourceManager.getPluralStringValueSync(res.id, value) ?? ''
    return format.replace('%1$d', value.toString())
  }
  private footerLabel(): string {
    return this.str($r('app.string.screen_advanced_settings_live_location_section_footer'))
      .replace('%1$s', this.str($r('app.string.screen_advanced_settings_live_location_section_footer_link')))
  }

  @Builder
  private content() {
    Column() {
      Text($r('app.string.screen_advanced_settings_live_location_section_title'))
        .fontSize(14).fontWeight(FontWeight.Medium).fontColor($r('app.color.compound_text_secondary'))
        .padding({ left: 16, right: 16, top: 24, bottom: 8 })
      Text($r('app.string.screen_advanced_settings_live_location_section_description'))
        .fontSize(14).fontColor($r('app.color.compound_text_secondary'))
        .padding({ left: 16, right: 16, bottom: 8 })
      Column({ space: 16 }) {
        Text(this.distanceLabel()).fontSize(17).fontColor($r('app.color.compound_text_primary'))
        Row() {
          Text('1m').fontSize(16).fontColor($r('app.color.compound_text_secondary'))
          Slider({ min: 1, max: 100, value: this.vm.sliderValue, step: 1 })
            .layoutWeight(1).padding({ left: 12, right: 12 })
            .onChange((value: number, mode: SliderChangeMode) => {
              this.vm.move(value)
              if (mode === SliderChangeMode.End || mode === SliderChangeMode.Click) void this.vm.save()
            })
          Text('100m').fontSize(16).fontColor($r('app.color.compound_text_secondary'))
        }.width('100%').alignItems(VerticalAlign.Center)
      }.width('100%').alignItems(HorizontalAlign.Start)
        .padding({ left: 16, right: 16, top: 12, bottom: 12 })
      Text(this.footerLabel()).fontSize(14).fontColor($r('app.color.compound_text_secondary'))
        .padding({ left: 16, right: 16, top: 8, bottom: 16 })
        .onClick(() => this.onOpenAppSettingsClick?.())
    }.width('100%').alignItems(HorizontalAlign.Start)
  }

  build() {
    NavDestination() {
      ElementPreferencePage({ title: this.str($r('app.string.common_location_sharing')),
        onBackClick: () => this.pathStack.pop(), content: () => { this.content() } })
    }.hideTitleBar(true).backgroundColor(elementTheme.canvas())
      .onReady((ctx: NavDestinationContext) => {
        this.pathStack = ctx.pathStack
        const params = ctx.pathInfo.param as LocationSettingsParams
        const context = this.getUIContext().getHostContext() as common.UIAbilityContext
        this.onOpenAppSettingsClick = params?.onOpenAppSettingsClick ?? (() => {
          void abilityAccessCtrl.createAtManager().requestPermissionOnSetting(context,
            ['ohos.permission.LOCATION', 'ohos.permission.APPROXIMATELY_LOCATION']).catch(() => {
            console.warn('Unable to open location permission settings')
          })
        })
        this.vm.load({ preferences: params?.preferences ?? new AppLocationDistancePreferences(context),
          onOpenAppSettingsClick: params?.onOpenAppSettingsClick })
      })
  }
}
