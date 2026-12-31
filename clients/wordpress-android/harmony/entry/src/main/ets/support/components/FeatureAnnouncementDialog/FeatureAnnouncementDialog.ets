import { FeatureAnnouncementListItem } from './FeatureAnnouncementListItem';
import {
  FeatureAnnouncementItemModel,
  FeatureAnnouncementPendingAction
} from '../../model/FeatureAnnouncementDialog/FeatureAnnouncementTypes';
import { FeatureAnnouncementDialogViewModel } from '../../viewmodel/FeatureAnnouncementDialogViewModel';

/**
 * FeatureAnnouncementDialogFragment — full-screen what's-new dialog (feature_announcement_dialog_fragment.xml).
 * Hosts: AppSettingsPage (manual) and WPMainActivity (auto on upgrade).
 */
@ComponentV2
export struct FeatureAnnouncementDialog {
  @Event onDismiss: () => void = () => {};
  @Event onOpenDetailsUrl: (url: string) => void = (_url: string) => {};

  @Local private vm: FeatureAnnouncementDialogViewModel = new FeatureAnnouncementDialogViewModel();

  aboutToAppear(): void {
    this.vm.start();
    this.vm.onSessionStarted();
  }

  aboutToDisappear(): void {
    this.vm.onSessionPaused();
    this.vm.onSessionEnded();
  }

  @Monitor('vm.pendingAction')
  private onPendingAction(): void {
    const action = this.vm.consumePendingAction();
    if (action === FeatureAnnouncementPendingAction.DISMISS) {
      this.onDismiss();
      return;
    }
    if (action === FeatureAnnouncementPendingAction.OPEN_DETAILS_URL) {
      this.onOpenDetailsUrl(this.vm.detailsUrl);
    }
  }

  @Builder
  private findOutMoreFooter(onFindMore: () => void) {
    Row() {
      Button({ type: ButtonType.Normal }) {
        Text($r('app.string.feature_announcement_find_out_mode'))
          .fontSize($r('app.float.text_sz_medium'))
          .fontColor($r('app.color.m3_sys_color_light_primary'))
      }
        .height(48)
        .backgroundColor(Color.Transparent)
        .onClick(onFindMore)
    }
    .width('100%')
    .justifyContent(FlexAlign.Center)
  }

  build() {
    // HIT-TEST: covers-below: FeatureAnnouncementDialogFragment full-screen dialog (styles.xml FeatureAnnouncementDialogFragment)
    Column() {
        Text($r('app.string.feature_announcement_dialog_label', $r('app.string.app_name')))
          .fontSize($r('app.float.text_sz_extra_extra_large'))
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.m3_sys_color_light_on_surface'))
          .width('100%')
          .margin({ top: $r('app.float.feature_announcement_top_margin') })

        if (this.vm.isProgressVisible) {
          // HIT-TEST: blocks-input: feature_list_progress_container while announcement loads (feature_announcement_dialog_fragment.xml:56-68)
          Column() {
            LoadingProgress()
              .width(48)
              .height(48)
          }
          .layoutWeight(1)
          .width('100%')
          .justifyContent(FlexAlign.Center)
          .alignItems(HorizontalAlign.Center)
          .backgroundColor($r('app.color.m3_sys_color_light_background'))
        } else {
          Scroll() {
            Column() {
              Text($r('app.string.version_with_name_param', this.vm.appVersion))
                .fontSize($r('app.float.text_sz_medium'))
                .fontColor($r('app.color.m3_sys_color_light_on_surface_variant'))
                .width('100%')
                .margin({ top: $r('app.float.margin_extra_large') })

              Column() {
                ForEach(
                  this.vm.featureItems,
                  (item: FeatureAnnouncementItemModel, index: number) => {
                    FeatureAnnouncementListItem({ item: item })
                  },
                  (item: FeatureAnnouncementItemModel, index: number) => `${item.title}|${item.subtitle}|${index}`
                )
                if (this.vm.isFindOutMoreVisible) {
                  this.findOutMoreFooter(() => this.vm.onFindMoreButtonPressed())
                }
              }
              .width('100%')
              .margin({ top: $r('app.float.margin_extra_medium_large') })
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
          }
          .layoutWeight(1)
          .width('100%')
          .align(Alignment.TopStart)
        }

      Column() {
        Button({ type: ButtonType.Normal }) {
          Text($r('app.string.continue_label'))
            .fontSize($r('app.float.text_sz_medium'))
            .fontColor($r('app.color.white'))
        }
          .width('100%')
          .height(48)
          .backgroundColor($r('app.color.m3_sys_color_light_primary'))
          .borderRadius(8)
          .onClick(() => this.vm.onCloseDialogButtonPressed())
      }
      .width('100%')
      .padding({
        left: $r('app.float.margin_extra_large'),
        right: $r('app.float.margin_extra_large'),
        top: $r('app.float.margin_large'),
        bottom: $r('app.float.margin_large')
      })
      .backgroundColor($r('app.color.m3_sys_color_light_surface'))
    }
    .width('100%')
    .constraintSize({ minHeight: '100%' })
    .alignItems(HorizontalAlign.Start)
    .padding({
      left: $r('app.float.dialog_fragment_content_margin'),
      right: $r('app.float.dialog_fragment_content_margin')
    })
    .backgroundColor($r('app.color.m3_sys_color_light_background'))
  }
}