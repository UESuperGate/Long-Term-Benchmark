import { promptAction } from '@kit.ArkUI'
import { ConversationTestItem, InternalConversationTestPageViewModel } from './viewmodel/InternalConversationTestPageViewModel'

interface ConversationTestParams {
  hasWallpaper?: boolean
}

@Builder
export function InternalConversationTestPageBuilder() {
  InternalConversationTestPage()
}

@ComponentV2
export struct InternalConversationTestPage {
  @Local private viewModel: InternalConversationTestPageViewModel = new InternalConversationTestPageViewModel()
  @Local private hasWallpaper: boolean = false

  build() {
    NavDestination() {
      List() {
        ForEach(this.viewModel.items, (item: ConversationTestItem) => {
          ListItem() {
            Row() {
              if (!item.incoming) { Blank() }
              Text(item.text)
                .padding(12)
                .borderRadius(16)
                .backgroundColor(item.incoming ? $r('app.color.signal_colorSurface') : $r('app.color.conversation_blue'))
                .onClick(() => promptAction.showToast({ message: "Can't touch this." }))
              if (item.incoming) { Blank() }
            }
            .width('100%')
            .justifyContent(FlexAlign.Start)
          }
        }, (item: ConversationTestItem) => `${item.id}-${item.text}-${item.incoming}`)
      }
      .width('100%')
      .height('100%')
      .backgroundColor(this.hasWallpaper ? $r('app.color.internal_conversation_test_wallpaper') : $r('app.color.signal_colorSurface'))
    }
    .hideTitleBar(true)
    .onReady((ctx: NavDestinationContext) => {
      const params = ctx.pathInfo.param as ConversationTestParams | undefined
      this.hasWallpaper = params?.hasWallpaper ?? false
    })
  }
}
