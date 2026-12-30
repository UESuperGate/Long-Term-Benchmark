import { wikiTheme } from '../configuration/WikiTheme'
import { common } from '@kit.AbilityKit'
import { WikiTopAppBar } from '../configuration/components/WikiTopAppBar/WikiTopAppBar'
import { ActivityTabCustomizationParams, ActivityTabCustomizationItem } from './model/ActivityTabCustomizationPage/ActivityTabCustomizationItem'
import { ActivityTabCustomizationPageViewModel } from './viewmodel/ActivityTabCustomizationPageViewModel'

@Builder
export function ActivityTabCustomizationPageBuilder() {
  ActivityTabCustomizationPage()
}

@ComponentV2
export struct ActivityTabCustomizationPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: ActivityTabCustomizationPageViewModel = new ActivityTabCustomizationPageViewModel()

  private close(): void {
    // Android ActivityTabCustomizationActivity.kt:48-50 calls finish() and returns to its Activity tab host.
    this.pathStack.pop()
  }

  @Builder
  private moduleRow(key: string, title: ResourceStr, enabled: boolean) {
    Row() {
      Text(title).fontSize(16).fontColor(wikiTheme.primary).layoutWeight(1)
      Toggle({ type: ToggleType.Switch, isOn: enabled })
        .selectedColor(wikiTheme.progressive)
        .switchPointColor(enabled ? wikiTheme.paper : wikiTheme.secondary)
        .switchStyle({ unselectedColor: wikiTheme.paper })
        .onChange((checked: boolean) => this.vm.setEnabled(key, checked))
    }.width('100%').constraintSize({ minHeight: 56 })
      .padding({ left: 16, right: 16 })
      .backgroundColor(wikiTheme.paper)
  }

  build() {
    NavDestination() {
      Column() {
        WikiTopAppBar({
          title: $r('app.string.activity_tab_menu_customize'),
          onNavigationClick: () => this.close()
        })
        Scroll() {
          Column() {
            Text($r('app.string.activity_tab_menu_customize_description'))
              .fontSize(12).fontColor(wikiTheme.secondary)
              .padding({ left: 16, right: 16, bottom: 16 })
            ForEach(this.vm.rows(), (item: ActivityTabCustomizationItem) => {
              this.moduleRow(item.key, item.title, item.enabled)
              if (item.key !== 'timeline') {
                Divider().color(wikiTheme.border).strokeWidth(1)
              }
            }, (item: ActivityTabCustomizationItem) => `${item.key}:${item.enabled}`)
          }.width('100%').padding({ top: 16, bottom: 16 }).alignItems(HorizontalAlign.Start)
        }.width('100%').layoutWeight(1).align(Alignment.TopStart)
      }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
    }.hideTitleBar(true).backgroundColor(wikiTheme.background)
      .onReady((ctx: NavDestinationContext) => {
        this.pathStack = ctx.pathStack
        this.vm.load(this.getUIContext().getHostContext() as common.UIAbilityContext)
        const params = ctx.pathInfo.param as ActivityTabCustomizationParams
        if (params) {
          if (params.haveAtLeastOneDonation !== undefined) this.vm.haveAtLeastOneDonation = params.haveAtLeastOneDonation
          if (params.areGamesAvailable !== undefined) this.vm.areGamesAvailable = params.areGamesAvailable
        }
      })
  }
}
