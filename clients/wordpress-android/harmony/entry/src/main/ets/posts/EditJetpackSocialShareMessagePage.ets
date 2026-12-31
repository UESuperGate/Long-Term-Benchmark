import { EditJetpackSocialShareMessagePageViewModel } from './viewmodel/EditJetpackSocialShareMessagePageViewModel'

interface ShareMessageArgs {
  EXTRA_SOCIAL_SHARE_MESSAGE: string
}

interface ShareMessageResult {
  resultUpdatedShareMessage: string
}

@Builder
export function EditJetpackSocialShareMessagePageBuilder() {
  EditJetpackSocialShareMessagePage()
}

@ComponentV2
export struct EditJetpackSocialShareMessagePage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local private vm: EditJetpackSocialShareMessagePageViewModel = new EditJetpackSocialShareMessagePageViewModel()

  private finish(): void {
    const result: ShareMessageResult = { resultUpdatedShareMessage: this.vm.result() }
    this.pathStack.pop(result)
  }

  build() {
    NavDestination() {
      Column() {
        Row() {
          Button($r('app.string.back')).onClick(() => this.finish())
          Text($r('app.string.post_settings_jetpack_social_share_message_title')).layoutWeight(1)
        }.width('100%')
        Scroll() {
          Column() {
            Row() {
              TextArea({ text: this.vm.message })
                .layoutWeight(1)
                .maxLength(255)
                .onChange((value: string) => this.vm.update(value))
              Button($r('app.string.post_settings_jetpack_social_share_message_clear'))
                .onClick(() => this.vm.update(''))
            }.width('100%').padding({ top: 16, bottom: 16 })
            Text($r('app.string.post_settings_jetpack_social_share_message_description'))
          }.alignItems(HorizontalAlign.Center).width('100%').padding(16)
        }.align(Alignment.TopStart).layoutWeight(1)
      }.width('100%').height('100%')
    }
    .hideTitleBar(true)
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
      const args = ctx.pathInfo.param as ShareMessageArgs
      if (args && args.EXTRA_SOCIAL_SHARE_MESSAGE !== undefined) {
        this.vm.start(args.EXTRA_SOCIAL_SHARE_MESSAGE)
      }
    })
    .onBackPressed(() => {
      this.finish()
      return true
    })
  }
}
