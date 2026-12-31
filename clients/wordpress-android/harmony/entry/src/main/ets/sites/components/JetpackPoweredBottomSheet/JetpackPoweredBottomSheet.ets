import { JetpackOverlayLottie } from '../../../support/components/JetpackFeatureFullScreenOverlayDialog/JetpackOverlayLottie';
import { BottomSheetHandleView } from '../../../pages/components/MainBottomSheet/BottomSheetHandleView';
import {
  JetpackPoweredBottomSheetViewModel
} from '../../viewmodel/JetpackPoweredBottomSheetViewModel';
import {
  JetpackPoweredHostTab,
  JetpackPoweredPendingAction
} from '../../model/JetpackPoweredBottomSheet/JetpackPoweredTypes';
import { i18n } from '@kit.LocalizationKit';

@ComponentV2
export struct JetpackPoweredBottomSheet {
  @Param fullScreen: boolean = false;
  @Param hostTab: JetpackPoweredHostTab = JetpackPoweredHostTab.MY_SITE;
  @Event onDismiss: () => void = () => {};
  @Event onOpenPlayStore: () => void = () => {};

  @Local private vm: JetpackPoweredBottomSheetViewModel = new JetpackPoweredBottomSheetViewModel();

  aboutToAppear(): void {
    const isRtl = i18n.isRTL(i18n.System.getSystemLanguage());
    this.vm.initialize(this.fullScreen, this.hostTab, isRtl);
    this.dispatchPendingAction();
  }

  @Monitor('vm.pendingAction')
  private onPendingAction(): void {
    this.dispatchPendingAction();
  }

  private dispatchPendingAction(): void {
    const action = this.vm.consumePendingAction();
    if (action === JetpackPoweredPendingAction.NONE) {
      return;
    }
    if (action === JetpackPoweredPendingAction.OPEN_PLAY_STORE) {
      this.onOpenPlayStore();
    }
    this.onDismiss();
  }

  build() {
    Column() {
      if (this.vm.shouldRenderContent) {
        BottomSheetHandleView()
        Column({ space: 16 }) {
          JetpackOverlayLottie({ rawName: this.vm.lottieRawName })
          Text(this.vm.titleRes)
            .fontSize(20)
            .fontWeight(FontWeight.Bold)
            .textAlign(TextAlign.Center)
          Text(this.vm.captionRes)
            .fontSize(14)
            .textAlign(TextAlign.Center)
          if (this.vm.showPrimaryButton) {
            Button(this.vm.primaryButtonRes)
              .width('100%')
              .backgroundColor(this.vm.primaryButtonColor)
              .onClick(() => this.vm.openJetpackAppDownloadLink())
          }
          if (this.vm.showSecondaryButton) {
            Button(this.vm.secondaryButtonRes)
              .width('100%')
              .onClick(() => this.vm.dismissBottomSheet())
          }
        }
        .width('100%')
        .padding(24)
      }
    }
    .width('100%')
    .height(this.vm.useFullHeightLayout ? '100%' : undefined)
  }
}