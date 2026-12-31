import { NewCallPageViewModel } from './viewmodel/NewCallPageViewModel'
import { AppSettingsShellParams } from './NavigationParams'

@Builder
export function NewCallPageBuilder() {
  NewCallPage()
}

@ComponentV2
export struct NewCallPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local model: NewCallPageViewModel = new NewCallPageViewModel()
  @Local menuVisible: boolean = false

  build() {
    NavDestination() {
      Column() {
        Row() {
          Image($r('app.media.symbol_arrow_start_24'))
            .onClick(() => this.pathStack.pop())
          Text($r('app.string.NewCallActivity__new_call')).layoutWeight(1)
          Image($r('app.media.symbol_more_vertical'))
            .accessibilityText($r('app.string.NewConversationActivity__accessibility_open_top_bar_menu'))
            .accessibilityDescription($r('app.string.NewConversationActivity__accessibility_open_top_bar_menu'))
            .onClick(() => { this.menuVisible = !this.menuVisible })
        }.width('100%')
        if (this.menuVisible) {
          Button($r('app.string.new_conversation_activity__refresh'))
            .onClick(() => {
              this.model.refresh()
              this.menuVisible = false
            })
          Button($r('app.string.text_secure_normal__invite_friends'))
            .onClick(() => {
              this.menuVisible = false
              const p: AppSettingsShellParams = { selected: 'InvitePage' }
              this.pathStack.pushPathByName('AppSettingsShell', p)
            })
        }
        // RecipientPicker is a shared component owned by NewConversationPage.
        // The integration step must connect its search, selection and refresh callbacks.
        Blank().layoutWeight(1)
      }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.signal_colorSurface1'))
    .onReady((ctx: NavDestinationContext) => { this.pathStack = ctx.pathStack })
  }
}
