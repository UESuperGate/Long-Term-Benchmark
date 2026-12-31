// Embedded content of the root Navigation. MainActivity starts on the Chats tab.
@ComponentV2
export struct MainPage {
  @Param onNavigate: (name: string) => void = (_name: string) => {}
  @Local private tab: number = 0

  @Builder
  private tabButton(label: Resource, index: number) {
    Column() {
      Text(label).fontWeight(this.tab === index ? FontWeight.Bold : FontWeight.Normal)
    }
    .layoutWeight(1)
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .onClick(() => { this.tab = index })
  }

  build() {
    Column() {
      // TODO(data-layer): bind the list and navigation state to Signal's data layer.
      Column() {
        if (this.tab === 0) {
          Text($r('app.string.ConversationListTabs__chats'))
        } else if (this.tab === 1) {
          Text($r('app.string.ConversationListTabs__calls'))
        } else {
          Text($r('app.string.ConversationListTabs__stories'))
        }
        Blank()
        if (this.tab === 0) {
          Button($r('app.string.conversation_list_fragment__fab_content_description'))
            .onClick(() => { this.onNavigate('NewConversationPage') })
        } else if (this.tab === 1) {
          Button($r('app.string.CallLogFragment__start_a_new_call'))
            .onClick(() => { this.onNavigate('NewCallPage') })
        } else {
          Button($r('app.string.conversation_list_fragment__open_camera_description'))
            .onClick(() => { this.onNavigate('CameraXPage') })
        }
      }
      .layoutWeight(1)
      .width('100%')
      .alignItems(HorizontalAlign.Start)

      Row() {
        Image($r('app.media.symbol_settings_android_24'))
          .width(24)
          .height(24)
          .margin({ left: 16 })
          .fillColor($r('app.color.signal_colorOnSurface'))
          .onClick(() => {
            this.onNavigate('AppSettingsNavigationPage')
          })
        this.tabButton($r('app.string.ConversationListTabs__chats'), 0)
        this.tabButton($r('app.string.ConversationListTabs__calls'), 1)
        this.tabButton($r('app.string.ConversationListTabs__stories'), 2)
      }
      .width('100%')
      .height(80)
    }
    .width('100%')
    .height('100%')
    .alignItems(HorizontalAlign.Start)
  }
}
