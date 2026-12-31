@Builder
export function CheckoutFlowPageBuilder() {
  CheckoutFlowPage()
}

interface CheckoutFlowArguments {
  in_app_payment_type?: string
}

@ComponentV2
export struct CheckoutFlowPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local private giftFlow: boolean = false

  build() {
    NavDestination() {
      Column() {
        Row() {
          Button($r('app.string.AddUsernameScreen__cancel'))
            .onClick(() => { this.pathStack.pop() })
        }.width('100%').justifyContent(FlexAlign.Start)

        if (this.giftFlow) {
          Column() {
            Text($r('app.string.GiftFlowStartFragment__donate_for_a_friend'))
              .textAlign(TextAlign.Center)
              .fontWeight(FontWeight.Bold)
            // TODO(data-layer): GiftFlowStartFragment shows loading until gift prices and badge load.
            LoadingProgress()
          }.width('100%').layoutWeight(1)
          Button($r('app.string.GiftFlowStartFragment__next'))
            .width('100%')
            .enabled(false)
            .onClick(() => { this.pathStack.pushPathByName('GiftFlowRecipientSelectionPage', null) })
        } else {
          Scroll() {
            Column() {
              Text($r('app.string.DonateToSignalFragment__privacy_over_profit'))
                .textAlign(TextAlign.Center)
                .fontWeight(FontWeight.Bold)
              Text($r('app.string.DonateToSignalFragment__private_messaging'))
                .textAlign(TextAlign.Center)
                .margin({ top: 8, bottom: 24 })
              // TODO(data-layer): Render badge, currency, donation type, amounts, and checkout state.
            }.width('100%').alignItems(HorizontalAlign.Center)
          }.layoutWeight(1).width('100%').align(Alignment.TopStart)
        }
      }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.signal_colorBackground'))
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
      const args = ctx.pathInfo.param as CheckoutFlowArguments
      this.giftFlow = args?.in_app_payment_type === 'ONE_TIME_GIFT'
    })
  }
}
