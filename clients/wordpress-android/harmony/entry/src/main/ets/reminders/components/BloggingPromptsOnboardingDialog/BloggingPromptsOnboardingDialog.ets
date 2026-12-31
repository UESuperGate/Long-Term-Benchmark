import { tintFilter } from '../../../pages/common/IconTint';
import { BloggingPromptsOnboardingPromptCard } from './BloggingPromptsOnboardingPromptCard';
import {
  BloggingPromptsOnboardingDialogType,
  BloggingPromptsOnboardingPendingAction
} from '../../model/BloggingPromptsOnboardingDialog/BloggingPromptsOnboardingTypes';
import { BloggingPromptsOnboardingDialogViewModel } from '../../viewmodel/BloggingPromptsOnboardingDialogViewModel';

/**
 * FeatureIntroductionDialogFragment + blogging_prompts_onboarding_dialog_content_view.xml.
 * Mount via openCustomDialog / full-height bindSheet on WPMainActivity and BloggingReminderBottomSheet hosts.
 */
@ComponentV2
export struct BloggingPromptsOnboardingDialog {
  @Param dialogType: BloggingPromptsOnboardingDialogType = BloggingPromptsOnboardingDialogType.ONBOARDING;
  /** Set to ChooseSiteActivity KEY_SITE_LOCAL_ID after site picker pop; reset to -1 before next pick. */
  @Param sitePickerLocalId: number = -1;
  @Event onDismiss: () => void = () => {};
  @Event onOpenEditor: (promptId: number) => void = (_promptId: number) => {};
  @Event onOpenSitePicker: (preselectedSiteLocalId: number) => void = (_siteId: number) => {};
  @Event onOpenRemindersIntro: (siteLocalId: number) => void = (_siteId: number) => {};

  @Local private vm: BloggingPromptsOnboardingDialogViewModel = new BloggingPromptsOnboardingDialogViewModel();

  aboutToAppear(): void {
    this.vm.start(this.dialogType);
    this.dispatchPendingAction();
  }

  @Monitor('vm.pendingAction')
  private onPendingAction(): void {
    this.dispatchPendingAction();
  }

  @Monitor('sitePickerLocalId')
  private onSitePickerResult(): void {
    if (this.sitePickerLocalId >= 0) {
      this.vm.onSiteSelected(this.sitePickerLocalId);
    }
  }

  private dispatchPendingAction(): void {
    const action = this.vm.consumePendingAction();
    if (action === BloggingPromptsOnboardingPendingAction.NONE) {
      return;
    }
    if (action === BloggingPromptsOnboardingPendingAction.DISMISS) {
      this.onDismiss();
      return;
    }
    if (action === BloggingPromptsOnboardingPendingAction.OPEN_EDITOR) {
      // OVERLAY: WPMainActivity editor launch — ActivityLauncher.createOpenEditorWithBloggingPromptIntent
      this.onOpenEditor(this.vm.pendingPromptId);
      this.onDismiss();
      return;
    }
    if (action === BloggingPromptsOnboardingPendingAction.OPEN_SITE_PICKER) {
      // edges_out ChooseSitePage — BloggingPromptsOnboardingDialogFragment.kt:182-187
      this.onOpenSitePicker(this.vm.pendingSitePickerPreselectId);
      return;
    }
    if (action === BloggingPromptsOnboardingPendingAction.OPEN_REMINDERS_INTRO) {
      this.onDismiss();
      this.onOpenRemindersIntro(this.vm.pendingSiteLocalId);
    }
  }

  @Builder
  private onboardingContent() {
    Column() {
      Text($r('app.string.blogging_prompts_onboarding_content_top'))
        .width('100%')
        .textAlign(TextAlign.Center)
        .fontSize($r('app.float.text_sz_medium'))
        .fontColor($r('app.color.m3_sys_color_light_on_surface'))

      BloggingPromptsOnboardingPromptCard({
        promptText: this.vm.readyUi.promptText,
        showRespondentsRow: this.vm.readyUi.showRespondentsRow
      })
        .width('100%')
        .margin({ top: $r('app.float.margin_extra_medium_large') })
      .width('100%')
      .padding({
        left: $r('app.float.margin_extra_medium_large'),
        right: $r('app.float.margin_extra_medium_large')
      })

      Text($r('app.string.blogging_prompts_onboarding_content_bottom'))
        .width('100%')
        .margin({ top: $r('app.float.margin_extra_medium_large') })
        .padding({
          left: $r('app.float.margin_extra_medium_large'),
          right: $r('app.float.margin_extra_medium_large')
        })
        .textAlign(TextAlign.Center)
        .fontSize($r('app.float.text_sz_medium'))
        .fontColor($r('app.color.m3_sys_color_light_on_surface'))

      Text() {
        Span($r('app.string.blogging_prompts_onboarding_content_note_title'))
          .fontWeight(FontWeight.Bold)
        Span(' ')
        Span($r('app.string.blogging_prompts_onboarding_content_note_content'))
      }
        .width('100%')
        .margin({ top: $r('app.float.margin_extra_medium_large') })
        .textAlign(TextAlign.Center)
        .fontSize($r('app.float.text_sz_small'))
        .fontColor($r('app.color.m3_sys_color_light_on_surface'))
        .backgroundColor($r('app.color.zui_color_black_60'))
        .borderRadius(2)
        .padding($r('app.float.margin_large'))
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  build() {
  // HIT-TEST: covers-below: FeatureIntroductionDialogFragment full-screen shell (feature_introduction_dialog_fragment.xml)
    Stack({ alignContent: Alignment.Bottom }) {
      Column() {
        Row() {
          Blank().layoutWeight(1)
          Image($r('app.media.ic_close_white_24dp'))
            .width(48)
            .height(48)
            .padding($r('app.float.margin_medium'))
            .supportSvg2(true)
            .colorFilter(tintFilter($r('app.color.m3_sys_color_light_on_surface_variant')))
            .onClick(() => this.vm.onClosePressed())
        }
        .width('100%')

        Column() {
          Image($r('app.media.ic_outline_lightbulb_orange_gradient_40dp'))
            .width(40)
            .height(40)
            .supportSvg2(true)
            .margin({ bottom: $r('app.float.margin_medium') })
          Text($r('app.string.blogging_prompts_onboarding_header_title'))
            .width('100%')
            .textAlign(TextAlign.Center)
            .fontSize($r('app.float.text_sz_double_extra_large'))
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.m3_sys_color_light_on_surface'))
        }
        .width('100%')
        .justifyContent(FlexAlign.Start)
        .alignItems(HorizontalAlign.Center)
        .margin({ bottom: $r('app.float.margin_extra_large') })

        Scroll() {
          this.onboardingContent()
        }
        .layoutWeight(1)
        .width('100%')
        .align(Alignment.TopStart)
        .padding({
          left: $r('app.float.margin_extra_large'),
          right: $r('app.float.margin_extra_large')
        })

        Column() {
          if (this.vm.readyUi.isPrimaryButtonVisible) {
            Button({ type: ButtonType.Normal }) {
              Text(this.vm.readyUi.primaryButtonLabel)
                .fontSize($r('app.float.text_sz_medium'))
                .fontColor($r('app.color.white'))
            }
              .width('100%')
              .height(48)
              .margin({
                top: $r('app.float.margin_large'),
                bottom: $r('app.float.margin_medium')
              })
              .backgroundColor($r('app.color.m3_sys_color_light_primary'))
              .onClick(() => this.vm.onPrimaryButtonPressed())
          }
          if (this.vm.readyUi.isSecondaryButtonVisible) {
            Button({ type: ButtonType.Normal }) {
              Text(this.vm.readyUi.secondaryButtonLabel)
                .fontSize($r('app.float.text_sz_medium'))
                .fontColor($r('app.color.m3_sys_color_light_primary'))
            }
              .width('100%')
              .height(48)
              .margin({ bottom: $r('app.float.margin_large') })
              .backgroundColor(Color.Transparent)
              .border({
                width: 1,
                color: $r('app.color.m3_sys_color_light_outline')
              })
              .onClick(() => this.vm.onSecondaryButtonPressed())
          }
        }
        .width('100%')
        .justifyContent(FlexAlign.Start)
        .alignItems(HorizontalAlign.Start)
        .padding({
          left: $r('app.float.margin_extra_large'),
          right: $r('app.float.margin_extra_large')
        })
        .backgroundColor($r('app.color.m3_sys_color_light_surface'))
      }
      // HIT-TEST: covers-below: FeatureIntroductionDialogFragment match_parent column blocks host touches
      .width('100%')
      .height('100%')
      .justifyContent(FlexAlign.Start)
      .alignItems(HorizontalAlign.Start)
      .backgroundColor($r('app.color.m3_sys_color_light_background'))

      if (this.vm.snackbarMessage !== null) {
        Row() {
          Text(this.vm.snackbarMessage)
            .fontSize($r('app.float.text_sz_medium'))
            .fontColor($r('app.color.white'))
            .layoutWeight(1)
        }
        .width('100%')
        .padding({
          left: $r('app.float.margin_large'),
          right: $r('app.float.margin_large'),
          top: $r('app.float.margin_medium'),
          bottom: $r('app.float.margin_medium')
        })
        .backgroundColor($r('app.color.neutral_70'))
        .justifyContent(FlexAlign.Start)
        .margin({ bottom: 120 })
        .onClick(() => this.vm.clearSnackbar())
      }
    }
    .width('100%')
    .height('100%')
    .hitTestBehavior(HitTestMode.Transparent)
  }
}