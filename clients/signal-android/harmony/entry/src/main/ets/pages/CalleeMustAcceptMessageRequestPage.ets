import { CalleeMustAcceptMessageRequestPageViewModel } from './viewmodel/CalleeMustAcceptMessageRequestPageViewModel'

interface CalleeMessageRequestParams {
  recipientId?: string
  recipientName?: string
}

@Builder
export function CalleeMustAcceptMessageRequestPageBuilder() {
  CalleeMustAcceptMessageRequestPage()
}

@ComponentV2
export struct CalleeMustAcceptMessageRequestPage {
  @Local vm: CalleeMustAcceptMessageRequestPageViewModel = new CalleeMustAcceptMessageRequestPageViewModel()
  private pathStack: NavPathStack = new NavPathStack()
  private dismissTimer: number = -1

  aboutToDisappear(): void {
    if (this.dismissTimer !== -1) {
      clearTimeout(this.dismissTimer)
      this.dismissTimer = -1
    }
  }

  private scheduleDismiss(): void {
    if (this.dismissTimer !== -1) {
      clearTimeout(this.dismissTimer)
    }
    // CalleeMustAcceptMessageRequestActivity.java:32,79-84 closes after ten seconds.
    this.dismissTimer = setTimeout(() => this.pathStack.pop(), 10000)
  }

  build() {
    NavDestination() {
      Column() {
        // TODO(data-layer) Use the shared AvatarImageView recipient photo component.
        Image($r('app.media.ic_person_large'))
          .width(112)
          .height(112)
          .objectFit(ImageFit.Cover)
          .borderRadius(56)

        if (this.vm.recipientName.length > 0) {
          Text($r('app.string.CalleeMustAcceptMessageRequestDialogFragment__s_will_get_a_message_request_from_you', this.vm.recipientName))
            .fontSize(16)
            .lineHeight(22)
            .fontColor($r('app.color.signal_colorOnSurfaceVariant'))
            .textAlign(TextAlign.Center)
            .width('100%')
            .padding({ left: 20, right: 20 })
            .margin({ top: 20 })
        }

        Button($r('app.string.fw_ok'))
          .height(44)
          .backgroundColor($r('app.color.signal_colorPrimaryContainer'))
          .fontColor($r('app.color.signal_colorOnPrimaryContainer'))
          .margin({ top: 20 })
          .onClick(() => this.pathStack.pop())
      }
      .width('100%')
      .height('100%')
      .alignItems(HorizontalAlign.Center)
      .justifyContent(FlexAlign.Center)
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.signal_colorSurface'))
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
      const params = ctx.pathInfo.param as CalleeMessageRequestParams | undefined
      this.vm.setRecipient(params?.recipientId ?? '', params?.recipientName ?? '')
      this.scheduleDismiss()
    })
  }
}
