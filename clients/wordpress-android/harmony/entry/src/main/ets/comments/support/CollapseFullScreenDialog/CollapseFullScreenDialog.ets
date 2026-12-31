import {
  CollapseFullScreenContentCollapseHandler,
  CollapseFullScreenContentConfirmHandler,
  CollapseFullScreenDialogController,
  CollapseFullScreenDialogResult
} from '../../model/CollapseFullScreenDialog/CollapseFullScreenDialogTypes';

/**
 * Material full-screen dialog shell from CollapseFullScreenDialogFragment +
 * collapse_full_screen_dialog_fragment.xml. Embeds arbitrary content below the toolbar.
 * Mount with openCustomDialog / full-screen bindSheet on hosts (ReaderCommentListPage, etc.).
 */
@ComponentV2
export struct CollapseFullScreenDialog {
  @Param title: ResourceStr = '';
  /** Android Builder.setAction; empty hides the send menu action. */
  @Param actionLabel: ResourceStr = '';
  @Param hideHostActivityBar: boolean = false;
  @Param onContentCollapse: CollapseFullScreenContentCollapseHandler =
    (_controller: CollapseFullScreenDialogController) => false;
  @Param onContentConfirm: CollapseFullScreenContentConfirmHandler =
    (_controller: CollapseFullScreenDialogController) => false;
  @Event onCollapse: (result: CollapseFullScreenDialogResult | null) => void = () => {};
  @Event onConfirm: (result: CollapseFullScreenDialogResult | null) => void = () => {};
  @Event onDismiss: () => void = () => {};
  @Event onHostActivityBarHidden: () => void = () => {};
  @Event onHostActivityBarShown: () => void = () => {};
  @Event onControllerReady: (controller: CollapseFullScreenDialogController) => void = () => {};
  @BuilderParam content: (controller: CollapseFullScreenDialogController) => void =
    (_controller: CollapseFullScreenDialogController) => {};
  @Local private confirmEnabled: boolean = false;
  private dialogController: CollapseFullScreenDialogController = new CollapseFullScreenDialogController(
    (enabled: boolean) => {
      this.confirmEnabled = enabled;
    },
    (result: CollapseFullScreenDialogResult | null) => {
      this.finishCollapse(result);
    },
    (result: CollapseFullScreenDialogResult | null) => {
      this.finishConfirm(result);
    }
  );

  aboutToAppear(): void {
    if (this.hideHostActivityBar) {
      this.onHostActivityBarHidden();
    }
    this.onControllerReady(this.dialogController);
  }

  aboutToDisappear(): void {
    if (this.hideHostActivityBar) {
      this.onHostActivityBarShown();
    }
  }

  private finishCollapse(result: CollapseFullScreenDialogResult | null): void {
    this.onCollapse(result);
    this.onDismiss();
  }

  private finishConfirm(result: CollapseFullScreenDialogResult | null): void {
    this.onConfirm(result);
    this.onDismiss();
  }

  private handleCollapseTap(): void {
    if (this.onContentCollapse(this.dialogController)) {
      return;
    }
    this.dialogController.collapse(null);
  }

  private handleConfirmTap(): void {
    if (!this.confirmEnabled) {
      return;
    }
    if (this.onContentConfirm(this.dialogController)) {
      return;
    }
    this.dialogController.confirm(null);
  }

  private showAction(): boolean {
    if (typeof this.actionLabel === 'string') {
      return this.actionLabel.length > 0;
    }
    return true;
  }

  build() {
    // HIT-TEST: covers-below: CollapseFullScreenDialogFragment full-screen shell (collapse_full_screen_dialog_fragment.xml)
    Column() {
      Row() {
        Stack({ alignContent: Alignment.Center }) {
          Image($r('app.media.ic_chevron_down_white_24dp'))
            .width(24)
            .height(24)
            .fillColor($r('app.color.m3_sys_color_light_on_surface'))
        }
        .width($r('app.float.min_touch_target_sz'))
        .height($r('app.float.min_touch_target_sz'))
        .margin({ left: $r('app.float.keyline_second') })
        .accessibilityText($r('app.string.description_collapse'))
        .accessibilityDescription($r('app.string.description_collapse'))
        .accessibilityRole(AccessibilityRoleType.BUTTON)
        .onClick(() => {
          this.handleCollapseTap();
        })

        Text(this.title)
          .fontSize(20)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.m3_sys_color_light_on_surface'))
          .layoutWeight(1)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .margin({ left: $r('app.float.margin_medium'), right: $r('app.float.margin_medium') })

        if (this.showAction()) {
          Stack({ alignContent: Alignment.Center }) {
            Image($r('app.media.ic_send_white_24dp'))
              .width(24)
              .height(24)
              .fillColor($r('app.color.m3_sys_color_light_on_surface'))
              .opacity(this.confirmEnabled ? 1 : 0.38)
          }
          .width($r('app.float.min_touch_target_sz'))
          .height($r('app.float.min_touch_target_sz'))
          .margin({ right: $r('app.float.margin_medium') })
          .accessibilityText(this.actionLabel)
          .accessibilityDescription(this.actionLabel)
          .accessibilityRole(AccessibilityRoleType.BUTTON)
          .onClick(() => {
            this.handleConfirmTap();
          })
        }
      }
      .width('100%')
      .height($r('app.float.min_touch_target_sz'))
      .justifyContent(FlexAlign.Start)
      .backgroundColor($r('app.color.m3_sys_color_light_surface'))
      .shadow({
        radius: $r('app.float.appbar_elevation'),
        color: $r('app.color.cardview_shadow_start_color'),
        offsetX: 0,
        offsetY: 2
      })

      Column() {
        this.content(this.dialogController)
      }
      .width('100%')
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .height('100%')
    .alignItems(HorizontalAlign.Start)
    .backgroundColor($r('app.color.background'))
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
    .onKeyEvent((event: KeyEvent) => {
      if (event.type === KeyType.Down && event.keyCode === KeyCode.KEY_BACK) {
        this.handleCollapseTap();
        return true;
      }
      return false;
    })
  }
}