@ComponentV2
export struct ModalLayoutPickerTitlebar {
  @Param titleVisible: boolean = false;
  @Event onBack: () => void = () => {};
  @Event onPreviewMode: () => void = () => {};

  build() {
    Row() {
      Image($r('app.media.ic_arrow_left_white_24dp'))
        .width(48)
        .height(48)
        .padding($r('app.float.margin_medium'))
        .fillColor($r('app.color.layout_picker_on_surface'))
        .margin({ left: $r('app.float.negative_margin_medium') })
        .onClick(() => this.onBack())
        .accessibilityText($r('app.string.navigate_back_desc'))
        .accessibilityDescription($r('app.string.navigate_back_desc'))

      Text($r('app.string.mlp_choose_layout_title'))
        .layoutWeight(1)
        .fontSize($r('app.float.text_sz_extra_large'))
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.layout_picker_on_surface'))
        .opacity(this.titleVisible ? 1 : 0)
        .maxLines(1)
        .textAlign(TextAlign.Center)
        .textOverflow({ overflow: TextOverflow.Ellipsis })

      Image($r('app.media.ic_devices_white_24dp'))
        .width(48)
        .height(48)
        .padding($r('app.float.margin_medium'))
        .fillColor($r('app.color.layout_picker_on_surface'))
        .margin({ right: $r('app.float.margin_extra_large') })
        .onClick(() => this.onPreviewMode())
        .accessibilityText($r('app.string.preview_type_desc'))
        .accessibilityDescription($r('app.string.preview_type_desc'))
    }
    .width('100%')
    .height($r('app.float.toolbar_height'))
    .alignItems(VerticalAlign.Center)
    .justifyContent(FlexAlign.Start)
  }
}