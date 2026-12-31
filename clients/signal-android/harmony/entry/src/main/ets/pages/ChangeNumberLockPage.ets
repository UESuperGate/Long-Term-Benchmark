import { ChangeNumberLockPageViewModel } from './viewmodel/ChangeNumberLockPageViewModel';

interface ChangeNumberLockParams {
  // TODO(data-layer): test-only state until the change-number repository is connected.
  status?: string;
}

@Builder
export function ChangeNumberLockPageBuilder() {
  ChangeNumberLockPage();
}

@ComponentV2
export struct ChangeNumberLockPage {
  @Local private model: ChangeNumberLockPageViewModel = new ChangeNumberLockPageViewModel();
  private pathStack: NavPathStack = new NavPathStack();

  private returnHome(): void {
    this.pathStack.clear();
  }

  private submitLog(): void {
    this.pathStack.replacePathByName('SubmitDebugLogPage', null);
  }

  @Builder
  private statusDialog() {
    Column({ space: 16 }) {
      Text(this.model.status === 'confirmed' ?
        $r('app.string.ChangeNumberLockActivity__change_status_confirmed') :
        $r('app.string.ChangeNumberLockActivity__change_status_unconfirmed'))
        .fontSize(20).fontWeight(FontWeight.Medium)
      Text(this.model.status === 'confirmed' ?
        $r('app.string.ChangeNumberLockActivity__your_number_has_been_confirmed_as_s', '') :
        $r('app.string.ChangeNumberLockActivity__we_could_not_determine_the_status_of_your_change_number_request', ''))
      Row() {
        if (this.model.status !== 'confirmed') {
          Button($r('app.string.ChangeNumberLockActivity__submit_debug_log')).onClick(() => this.submitLog())
        }
        if (this.model.status === 'error') {
          Button($r('app.string.ChangeNumberLockActivity__leave')).onClick(() => this.pathStack.pop())
          Button($r('app.string.ChangeNumberLockActivity__retry')).onClick(() => this.model.retry())
        } else {
          Button($r('app.string.fw_ok')).onClick(() => this.returnHome())
        }
      }.width('100%').justifyContent(FlexAlign.End)
    }.padding(24).width('90%').backgroundColor($r('app.color.signal_colorPrimary'))
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.Center }) {
        Scroll() {
          Column() {
            Image($r('app.media.ic_warning_40')).width(64).height(64)
              .fillColor($r('app.color.signal_alert_primary')).margin({ top: 64 })
            Text($r('app.string.AccountSettingsFragment__change_phone_number'))
              .textAlign(TextAlign.Center).margin({ top: 24, left: 32, right: 32 })
            Text($r('app.string.ChangeNumberLockActivity__it_looks_like_you_tried_to_change_your_number_but_we_were_unable_to_determine_if_it_was_successful_rechecking_now'))
              .textAlign(TextAlign.Center).margin({ top: 12, left: 32, right: 32, bottom: 32 })
            LoadingProgress().width(48).height(48).color($r('app.color.signal_accent_primary')).margin({ top: 64 })
          }.width('100%')
        }.width('100%').height('100%').align(Alignment.TopStart)
        if (this.model.status !== 'checking') {
          this.statusDialog()
        }
      }.width('100%').height('100%')
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.signal_colorPrimary'))
    .onBackPressed(() => true)
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
      const params = ctx.pathInfo.param as ChangeNumberLockParams;
      if (params && params.status) {
        this.model.status = params.status;
      }
    })
  }
}
