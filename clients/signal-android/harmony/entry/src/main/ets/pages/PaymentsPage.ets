import { PaymentsPageViewModel } from './viewmodel/PaymentsPageViewModel';
import { PaymentsRecoveryNavParams } from './NavigationParams';
@Builder
export function PaymentsPageBuilder() { PaymentsPage() }
@ComponentV2
export struct PaymentsPage {
  private pathStack: NavPathStack = new NavPathStack();
  @Local model: PaymentsPageViewModel = new PaymentsPageViewModel();
  build() {
    NavDestination() {
      Column() {
        Row() {
          Image($r('app.media.symbol_arrow_start_24')).width(24).height(24).onClick(() => { this.pathStack.pop(); })
          Text($r('app.string.preferences__payments')).fontSize(22).layoutWeight(1).margin({ left: 16 })
        }.width('100%').height(56).padding({ left: 16, right: 16 })
        if (!this.model.enabled) {
          Scroll() {
            Column() {
              Text($r('app.string.PaymentsHomeFragment_introducing_payments')).fontSize(20).textAlign(TextAlign.Center)
              Image($r('app.media.ic_activate_payments')).margin({ top: 8 })
              Text($r('app.string.PaymentsHomeFragment__use_signal_to_send_and_receive')).fontColor($r('app.color.signal_text_secondary')).textAlign(TextAlign.Center).margin({ top: 16 }).constraintSize({ minHeight: 100 })
              if (this.model.activating) {
                Row() { LoadingProgress().width(20).height(20).margin({ right: 8 }); Text($r('app.string.PaymentsHomeFragment__activating_payments')) }.margin({ top: 16 })
              } else {
                Button($r('app.string.PaymentsHomeFragment__activate_payments')).margin({ top: 16 }).onClick(() => { this.model.activating = true; })
              }
              Button($r('app.string.PaymentsHomeFragment__restore_payments_account')).margin({ top: 8 }).onClick(() => {
                const p: PaymentsRecoveryNavParams = { isRestore: true };
                this.pathStack.pushPathByName('PaymentsRecoveryStartPage', p);
              })
            }.width('100%').padding({ left: 48, right: 48, top: 24, bottom: 24 })
          }.width('100%').layoutWeight(1).align(Alignment.TopStart)
        } else {
          Column() {
            // TODO(data-layer): MoneyView, conversion, activity, cards and availability.
            Text($r('app.string.PaymentsHomeFragment__unknown_amount')).padding(16)
            Row() {
              Button($r('app.string.PaymentsHomeFragment__add_funds')).onClick(() => { this.pathStack.pushPathByName('PaymentsAddMoneyPage', null); })
              Button($r('app.string.PaymentsHomeFragment__send')).onClick(() => { this.pathStack.pushPathByName('PaymentRecipientSelectionPage', null); })
            }
            Text($r('app.string.PaymentsHomeFragment__no_recent_activity_yet')).height(160).width('100%').textAlign(TextAlign.Center)
          }.width('100%').padding(16)
        }
      }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
    }.hideTitleBar(true).onReady((ctx: NavDestinationContext) => { this.pathStack = ctx.pathStack; })
  }
}
