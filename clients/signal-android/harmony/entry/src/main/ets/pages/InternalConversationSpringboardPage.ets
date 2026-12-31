import { InternalConversationSpringboardPageViewModel } from './viewmodel/InternalConversationSpringboardPageViewModel'
import { InternalConversationTestNavParams } from './NavigationParams'

@Builder
export function InternalConversationSpringboardPageBuilder() {
  InternalConversationSpringboardPage()
}

@ComponentV2
export struct InternalConversationSpringboardPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local private viewModel: InternalConversationSpringboardPageViewModel = new InternalConversationSpringboardPageViewModel()

  build() {
    NavDestination() {
      Column() {
        Row() {
          Text('‹')
            .fontSize(28)
            .onClick(() => this.pathStack.pop())
          Text($r('app.string.internal_conversation_springboard_title'))
            .fontSize(20)
            .margin({ left: 24 })
        }
        .width('100%')
        .height(56)
        .padding({ left: 16, right: 16 })

        Row() {
          Text($r('app.string.internal_conversation_springboard_launch'))
            .fontSize(16)
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 16, bottom: 16 })
        .onClick(() => {
          const p: InternalConversationTestNavParams = { hasWallpaper: this.viewModel.hasWallpaper }
          this.pathStack.pushPathByName('InternalConversationTestPage', p)
        })

        Row() {
          Text($r('app.string.internal_conversation_springboard_wallpaper'))
            .fontSize(16)
            .layoutWeight(1)
          Toggle({ type: ToggleType.Switch, isOn: this.viewModel.hasWallpaper })
            .onChange((value: boolean) => this.viewModel.setWallpaper(value))
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 16, bottom: 16 })
      }
      .width('100%')
      .height('100%')
      .alignItems(HorizontalAlign.Start)
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.signal_colorSurface'))
    .onReady((ctx: NavDestinationContext) => { this.pathStack = ctx.pathStack })
  }
}
