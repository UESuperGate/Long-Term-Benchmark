import { common } from '@kit.AbilityKit';
import { BarcodeScanningPageViewModel } from './viewmodel/BarcodeScanningPageViewModel';

@Builder
export function BarcodeScanningPageBuilder() { BarcodeScanningPage() }

@ComponentV2
export struct BarcodeScanningPage {
  @Local private vm: BarcodeScanningPageViewModel = new BarcodeScanningPageViewModel();
  @Monitor('vm.pageStatus')
  private onStatusChange(): void {
    if (this.vm.pageStatus === 'done') {
      this.finishWithResult();
    }
  }
  private pathStack: NavPathStack = new NavPathStack();
  private hostContext?: common.UIAbilityContext;

  build() {
    NavDestination() {
      Column() {
        if (this.vm.pageStatus === 'scanning' || this.vm.pageStatus === 'permission_unknown') {
          LoadingProgress().width(48).height(48)
        }
        if (this.vm.dialogVisible) {
          Column({ space: 12 }) {
            Text($r('app.string.barcode_scanning_alert_dialog_title')).fontWeight(FontWeight.Bold)
            Text(this.vm.pageStatus === 'settings' ?
              $r('app.string.barcode_scanning_alert_dialog_permanently_denied_message') :
              $r('app.string.barcode_scanning_alert_dialog_rationale_message'))
            Button(this.vm.pageStatus === 'settings' ?
              $r('app.string.barcode_scanning_alert_dialog_permanently_denied_cta_label') :
              $r('app.string.barcode_scanning_alert_dialog_rationale_cta_label'))
              .onClick(() => {
                if (this.vm.pageStatus === 'settings' && this.hostContext !== undefined) {
                  void this.vm.openAppSettings(this.hostContext);
                } else if (this.hostContext !== undefined) {
                  void this.vm.onGrantPressed(this.hostContext);
                }
              })
            Button($r('app.string.barcode_scanning_alert_dialog_dismiss_label'))
              .onClick(() => { this.vm.onCancelPressed(); this.finishWithResult(); })
          }.padding(24).width('100%')
        }
      }.width('100%').height('100%').justifyContent(FlexAlign.Center)
    }.hideTitleBar(true)
      .onReady((ctx: NavDestinationContext) => {
        this.pathStack = ctx.pathStack;
        const host = this.getUIContext().getHostContext();
        if (host !== undefined) {
          this.hostContext = host as common.UIAbilityContext;
          void this.vm.onPageReady(this.hostContext);
        }
      })
      .onBackPressed(() => {
        this.vm.onNavigateUp();
        this.finishWithResult();
        return true;
      })
  }

  private finishWithResult(): void {
    this.pathStack.pop(this.vm.lastResult);
  }
}