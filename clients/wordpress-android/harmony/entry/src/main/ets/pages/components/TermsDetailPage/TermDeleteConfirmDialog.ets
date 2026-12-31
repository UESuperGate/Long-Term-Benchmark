@ComponentV2
struct TermDialogButton {
  @Param label: ResourceStr = '';
  @Event onTap: () => void = () => {};

  build() {
    Button({ type: ButtonType.Normal, stateEffect: true }) {
      Text(this.label)
        .fontSize(14)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.colorPrimary'))
        .textCase(TextCase.UpperCase)
    }
    .backgroundColor(Color.Transparent)
    .borderRadius(4)
    .constraintSize({ minWidth: 64, minHeight: 48 })
    .padding({ left: 8, right: 8 })
    .onClick(() => { this.onTap(); })
  }
}

// TermsDataViewActivity.kt:431-440 MaterialAlertDialogBuilder
@ComponentV2
export struct TermDeleteConfirmDialog {
  @Param termName: string = '';
  @Event onCancel: () => void = () => {};
  @Event onConfirm: () => void = () => {};

  build() {
    Column() {
      Text($r('app.string.term_delete_confirmation_title'))
        .fontSize(20)
        .fontWeight(FontWeight.Medium)
        .width('100%')
        .padding({ left: 24, right: 24, top: 20, bottom: 8 })
      Text($r('app.string.term_delete_confirmation_message', this.termName))
        .fontSize(16)
        .fontColor($r('app.color.m3_sys_color_light_on_surface_variant'))
        .width('100%')
        .padding({ left: 24, right: 24, bottom: 8 })
      Row() {
        TermDialogButton({ label: $r('app.string.cancel'), onTap: () => { this.onCancel(); } })
        TermDialogButton({ label: $r('app.string.delete'), onTap: () => { this.onConfirm(); } })
      }
      .width('100%')
      .justifyContent(FlexAlign.End)
      .padding({ top: 2, bottom: 8 })
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }
}