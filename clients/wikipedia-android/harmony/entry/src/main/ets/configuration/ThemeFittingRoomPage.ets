import { LengthMetrics } from '@kit.ArkUI'
import { common } from '@kit.AbilityKit'
import { showDarkSystemBars, restoreSystemBars, SystemBarSnapshot } from './SystemBars'
import { wikiTheme } from './WikiTheme'
import { WikiCard } from './components/WikiCard/WikiCard'
import { WikiTopAppBar } from './components/WikiTopAppBar/WikiTopAppBar'
import { ThemeFittingRoomPageViewModel } from './viewmodel/ThemeFittingRoomPageViewModel'
import { ThemeChooserDialog } from './components/ThemeChooserDialog/ThemeChooserDialog'
import { defaultThemeChooserSettings, ThemeChooserSettings } from './viewmodel/ThemeChooserDialogViewModel'

@Builder
export function ThemeFittingRoomPageBuilder() {
  ThemeFittingRoomPage()
}

@ComponentV2
export struct ThemeFittingRoomPage {
  private pathStack: NavPathStack = new NavPathStack()
  private vm: ThemeFittingRoomPageViewModel = new ThemeFittingRoomPageViewModel()
  @Local showThemeChooser: boolean = false
  private previousBars?: SystemBarSnapshot
  private barsVisible: boolean = false

  private fittingThemeSettings(): ThemeChooserSettings {
    const settings = defaultThemeChooserSettings()
    settings.textSizeMultiplier = this.vm.textSizeMultiplier
    settings.fontFamily = this.vm.fontFamily
    return settings
  }

  private cancelThemeChooser(): void {
    this.showThemeChooser = false
    this.pathStack.pop()
  }

  @LocalBuilder
  preview() {
    Column({ space: 16 }) {
      Text($r('app.string.color_theme_test_title'))
        .width('100%')
        .fontSize(this.vm.bodySize * 1.6)
        .fontFamily(this.vm.fontFamily)
        .fontColor(wikiTheme.primary)
      Row({ space: 8 }) {
        Text($r('app.string.color_theme_test_text'))
          .layoutWeight(1)
          .fontFamily(this.vm.fontFamily)
          .fontColor(wikiTheme.primary)
          .fontSize(this.vm.bodySize)
          .lineSpacing(LengthMetrics.fp(8))
        Image($r('app.media.w_nav_mark'))
          .width(80)
          .height(80)
          .objectFit(ImageFit.Contain)
          .accessibilityLevel('no')
      }
      .width('100%')
      .alignItems(VerticalAlign.Top)
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding(16)
  }

  build() {
    NavDestination() {
      Column() {
        WikiTopAppBar({
          title: $r('app.string.preference_title_app_theme'),
          onNavigationClick: () => this.cancelThemeChooser()
        })
        Column() {
          WikiCard({ hasBorder: true, containerColor: wikiTheme.paper, content: this.preview })
        }
        .width('100%')
        .layoutWeight(1)
        .padding(8)
        .alignItems(HorizontalAlign.Start)
      }
      .width('100%')
      .height('100%')
      .alignItems(HorizontalAlign.Start)
      .backgroundColor(wikiTheme.border)
      .bindSheet(this.showThemeChooser, this.themeSheet(), {
        showClose: false, backgroundColor: wikiTheme.paper,
        onDisappear: () => { this.showThemeChooser = false }
      })
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.black'))
    .onBackPressed(() => {
      if (this.showThemeChooser) {
        this.cancelThemeChooser()
        return true
      }
      return false
    })
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
      // OVERLAY: ThemeChooserDialog
      this.showThemeChooser = true
    })
    .onShown(() => {
      this.barsVisible = true
      void showDarkSystemBars(this.getUIContext().getHostContext() as common.UIAbilityContext)
        .then((previous: SystemBarSnapshot | undefined) => {
          this.previousBars = previous
          if (!this.barsVisible) void restoreSystemBars(this.getUIContext().getHostContext() as common.UIAbilityContext, previous)
        })
    })
    .onHidden(() => {
      this.barsVisible = false
      void restoreSystemBars(this.getUIContext().getHostContext() as common.UIAbilityContext, this.previousBars)
    })
  }

  @Builder
  private themeSheet() {
    ThemeChooserDialog({
      invokeSource: 'themeFittingRoom',
      initialSettings: this.fittingThemeSettings(),
      onSettingsChanged: (settings) => this.vm.updateTypography(settings.textSizeMultiplier, settings.fontFamily),
      onCancelThemeChooser: () => this.cancelThemeChooser(),
      onDismiss: () => { this.showThemeChooser = false }
    })
  }
}
