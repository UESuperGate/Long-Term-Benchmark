import { common } from '@kit.AbilityKit'
import { WikiTopAppBar } from './components/WikiTopAppBar/WikiTopAppBar'
import { wikiTheme } from './WikiTheme'
import { tintFilter } from './IconTint'
import { notificationSettings, NotificationSettingsPageViewModel } from './viewmodel/NotificationSettingsPageViewModel'

@Builder
export function NotificationSettingsPageBuilder() {
  NotificationSettingsPage()
}

@ComponentV2
export struct NotificationSettingsPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: NotificationSettingsPageViewModel = notificationSettings

  private finish(): void {
    this.pathStack.pop(true, false)
  }

  @Builder
  category(label: Resource) {
    Text(label)
      .fontSize(14)
      .fontWeight(FontWeight.Medium)
      .fontColor(wikiTheme.progressive)
      .padding({ left: 16, right: 16, top: 16, bottom: 8 })
  }

  @Builder
  preferenceTitle(label: Resource) {
    Text(label)
      .fontSize(16)
      .fontColor(wikiTheme.primary)
      .padding({ top: 16, bottom: 20, right: 16 })
      .layoutWeight(1)
  }

  build() {
    NavDestination() {
      Column() {
        WikiTopAppBar({
          title: $r('app.string.notification_preferences_title'),
          elevation: 4,
          onNavigationClick: () => this.finish()
        }).zIndex(1)
        Scroll() {
          Column() {
            this.category($r('app.string.preference_category_push_notifications'))
            Row() {
              this.preferenceTitle($r('app.string.preference_title_customize_push_notifications'))
              Image($r('app.media.ic_chevron_forward_white_24dp'))
                .width(24).height(24)
                .supportSvg2(true)
                .colorFilter(tintFilter(wikiTheme.progressive))
                .accessibilityLevel('no')
            }
            .width('100%').padding({ left: 16, right: 16 })
            .onClick(() => {
              this.vm.customizePush(this.getUIContext().getHostContext() as common.UIAbilityContext)
            })
            Divider().strokeWidth(0.5).color(wikiTheme.border)
            this.category($r('app.string.preference_category_display_settings'))
            Row() {
              this.preferenceTitle($r('app.string.preference_title_hide_read_notifications'))
              Toggle({ type: ToggleType.Switch, isOn: this.vm.hideReadNotifications })
                .width(52).height(32)
                .selectedColor(wikiTheme.progressive)
                .accessibilityText($r('app.string.preference_title_hide_read_notifications'))
                .accessibilityDescription($r('app.string.preference_title_hide_read_notifications'))
                .onChange(async (value: boolean) => { await this.vm.setHideRead(value) })
            }
            .width('100%').padding({ left: 16, right: 16 })
            .onClick(async () => { await this.vm.setHideRead(!this.vm.hideReadNotifications) })
            Divider().strokeWidth(0.5).color(wikiTheme.border)
            // Disabled final preference in preferences_notifications.xml.
            Blank().height(56)
          }.width('100%').alignItems(HorizontalAlign.Start)
        }.width('100%').layoutWeight(1).align(Alignment.TopStart)
      }.width('100%').height('100%')
    }
    .hideTitleBar(true)
    .backgroundColor(wikiTheme.paper)
    .onReady(async (ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
      await this.vm.load(this.getUIContext().getHostContext()!)
    })
    .onBackPressed(() => {
      this.finish()
      return true
    })
  }
}
