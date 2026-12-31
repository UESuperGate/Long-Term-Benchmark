import { MlpButtonsUi } from '../../model/ModalLayoutPickerDialog/MlpTypes';

@ComponentV2
export struct ModalLayoutPickerBottomToolbar {
  @Param buttons: MlpButtonsUi = new MlpButtonsUi();
  @Event onCreateBlank: () => void = () => {};
  @Event onCreatePage: () => void = () => {};
  @Event onPreview: () => void = () => {};
  @Event onRetry: () => void = () => {};

  build() {
    Row() {
      if (this.buttons.createOrRetryContainerVisible()) {
        Column() {
          if (this.buttons.retryVisible) {
            Button($r('app.string.button_retry'), { type: ButtonType.Capsule })
              .width('100%')
              .backgroundColor($r('app.color.accent_50'))
              .fontColor($r('app.color.white'))
              .onClick(() => this.onRetry())
          }
          if (this.buttons.createBlankPageVisible) {
            Button($r('app.string.mlp_create_blank_page'), { type: ButtonType.Capsule })
              .width('100%')
              .backgroundColor($r('app.color.transparent'))
              .fontColor($r('app.color.accent_50'))
              .border({ width: 1, color: $r('app.color.accent_50') })
              .onClick(() => this.onCreateBlank())
          }
        }
        .layoutWeight(1)
        .margin({
          left: $r('app.float.mlp_bottom_button_horizontal_margin'),
          right: $r('app.float.mlp_bottom_button_horizontal_margin')
        })
      }

      if (this.buttons.previewVisible) {
        Button($r('app.string.mlp_preview_page'), { type: ButtonType.Capsule })
          .layoutWeight(1)
          .backgroundColor($r('app.color.transparent'))
          .fontColor($r('app.color.accent_50'))
          .border({ width: 1, color: $r('app.color.accent_50') })
          .margin({
            left: $r('app.float.mlp_bottom_button_horizontal_margin'),
            right: $r('app.float.mlp_bottom_button_horizontal_central_margin')
          })
          .onClick(() => this.onPreview())
      }

      if (this.buttons.createPageVisible) {
        Button($r('app.string.mlp_create_page'), { type: ButtonType.Capsule })
          .layoutWeight(1)
          .backgroundColor($r('app.color.accent_50'))
          .fontColor($r('app.color.white'))
          .margin({
            left: $r('app.float.mlp_bottom_button_horizontal_central_margin'),
            right: $r('app.float.mlp_bottom_button_horizontal_margin')
          })
          .onClick(() => this.onCreatePage())
      }
    }
    .width('100%')
    .padding({
      top: $r('app.float.picker_bottom_button_vertical_margin'),
      bottom: $r('app.float.picker_bottom_button_vertical_margin')
    })
    .backgroundColor($r('app.color.layout_picker_background'))
    .justifyContent(FlexAlign.Center)
  }
}