import { JetpackOverlayLottie } from './JetpackOverlayLottie';
import {
  JetpackFeatureCollectionOverlaySource,
  JetpackOverlayPendingAction
} from '../../model/JetpackFeatureFullScreenOverlayDialog/JetpackOverlayTypes';
import { JetpackFeatureFullScreenOverlayDialogViewModel } from '../../viewmodel/JetpackFeatureFullScreenOverlayDialogViewModel';
import { i18n } from '@kit.LocalizationKit';

/**
 * Full-screen bottom sheet from JetpackFeatureFullScreenOverlayFragment + jetpack_feature_removal_overlay.xml.
 * Mount via bindSheet(SheetSize.LARGE) or openCustomDialog; fillScreen behavior matches Android fillScreen().
 */
@ComponentV2
export struct JetpackFeatureFullScreenOverlayDialog {
  /** Android KEY_IS_DEEP_LINK_OVERLAY */
  @Param isDeepLinkOverlay: boolean = false;
  /** Android JetpackFeatureCollectionOverlaySource label; My Site learn-more uses "card". */
  @Param featureCollectionOverlaySource: string = JetpackFeatureCollectionOverlaySource.FEATURE_CARD;
  @Event onDismiss: () => void = () => {};
  @Event onOpenPlayStore: () => void = () => {};
  @Event onForwardToJetpack: () => void = () => {};
  @Local private vm: JetpackFeatureFullScreenOverlayDialogViewModel =
    new JetpackFeatureFullScreenOverlayDialogViewModel();

  aboutToAppear(): void {
    const isRtl = i18n.isRTL(i18n.System.getSystemLanguage());
    this.vm.initialize(this.isDeepLinkOverlay, this.featureCollectionOverlaySource, isRtl);
    this.dispatchPendingAction();
  }

  @Monitor('vm.pendingAction')
  private onPendingAction(): void {
    this.dispatchPendingAction();
  }

  private dispatchPendingAction(): void {
    const action = this.vm.consumePendingAction();
    if (action === JetpackOverlayPendingAction.NONE) {
      return;
    }
    if (action === JetpackOverlayPendingAction.OPEN_PLAY_STORE) {
      this.onOpenPlayStore();
    } else if (action === JetpackOverlayPendingAction.FORWARD_TO_JETPACK) {
      this.onForwardToJetpack();
    }
    if (action === JetpackOverlayPendingAction.DISMISS ||
      action === JetpackOverlayPendingAction.OPEN_PLAY_STORE ||
      action === JetpackOverlayPendingAction.FORWARD_TO_JETPACK) {
      this.onDismiss();
    }
  }

  build() {
    Column() {
      if (this.vm.shouldRenderContent) {
        Scroll() {
      Column() {
        if (this.vm.showCloseButton) {
          Row() {
            Image($r('app.media.ic_close_white_24dp'))
              .width(48)
              .height(48)
              .padding($r('app.float.margin_medium'))
              .onClick(() => this.vm.closeBottomSheet())
          }
          .width('100%')
          .padding({
            left: $r('app.float.jetpack_full_screen_overlay_margin_close_button'),
            top: $r('app.float.jetpack_full_screen_overlay_margin_close_button')
          })
        }
        Column() {
          if (this.vm.showIllustration) {
            JetpackOverlayLottie({ rawName: this.vm.lottieRawName })
              .margin({ top: $r('app.float.margin_64dp') })
          }
          if (this.vm.showTitle) {
            Text(this.vm.titleRes)
              .fontSize($r('app.float.text_sz_extra_extra_large'))
              .fontWeight(FontWeight.Bold)
              .width('100%')
              .textAlign(TextAlign.Start)
              .margin({ top: $r('app.float.margin_extra_medium_large') })
          }
          if (this.vm.showCaption) {
            Text(this.vm.captionRes)
              .fontSize($r('app.float.text_sz_medium'))
              .width('100%')
              .textAlign(TextAlign.Start)
              .margin({
                top: $r('app.float.margin_extra_medium_large'),
                bottom: $r('app.float.margin_large')
              })
          }
          if (this.vm.showMigrationText) {
            Text(this.vm.migrationRes)
              .fontSize($r('app.float.text_sz_medium'))
              .width('100%')
              .textAlign(TextAlign.Start)
              .margin({
                top: $r('app.float.jetpack_full_screen_overlay_margin_close_button'),
                bottom: $r('app.float.margin_large')
              })
          }
          Blank().layoutWeight(1)
          if (this.vm.showPrimaryButton) {
            Button(this.vm.primaryButtonRes, { type: ButtonType.Normal })
              .width('100%')
              .height($r('app.float.jetpack_bottom_sheet_button_height'))
              .fontSize($r('app.float.text_sz_medium'))
              .fontColor($r('app.color.white'))
              .backgroundColor($r('app.color.jetpack_green_50'))
              .borderRadius($r('app.float.margin_small_medium'))
              .margin({ top: $r('app.float.margin_small'), bottom: $r('app.float.margin_small') })
              .onClick(() => this.vm.openJetpackAppDownloadLink())
          }
          if (this.vm.showSecondaryButton) {
            Button(this.vm.secondaryButtonRes, { type: ButtonType.Normal })
              .width('100%')
              .backgroundColor(Color.Transparent)
              .fontColor($r('app.color.jp_feature_removal_overlay_secondary_button_color'))
              .fontSize($r('app.float.text_sz_medium'))
              .height($r('app.float.margin_extra_extra_large'))
              .margin({ bottom: $r('app.float.margin_extra_medium_large') })
              .onClick(() => this.vm.continueToFeature())
          }
        }
        .width('100%')
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)
        .padding({
          left: $r('app.float.margin_extra_extra_medium_large'),
          right: $r('app.float.margin_extra_extra_medium_large')
        })
      }
      .width('100%')
      .height('100%')
      .alignItems(HorizontalAlign.Start)
      .padding({ bottom: $r('app.float.margin_medium') })
        }
        .width('100%')
        .height('100%')
      }
    }
    .width('100%')
    .height('100%')
    .align(Alignment.TopStart)
    .margin({ top: $r('app.float.margin_small') })
    .backgroundColor($r('app.color.jetpack_powered_bottom_sheet_background'))
  }
}