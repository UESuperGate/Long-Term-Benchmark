@ComponentV2
export struct ModalLayoutPickerHeaderSection {
  @Param titleVisible: boolean = false;
  @Param descriptionVisible: boolean = true;

  build() {
    Column() {
      Text($r('app.string.mlp_choose_layout_title'))
        .fontSize($r('app.float.text_sz_extra_extra_large'))
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.layout_picker_on_surface'))
        .width('100%')
        .opacity(this.titleVisible ? 1 : 0)
        .margin({
          top: $r('app.float.mlp_titles_top_margin'),
          bottom: $r('app.float.mlp_titles_bottom_margin')
        })
        .textAlign(TextAlign.Start)

      Text($r('app.string.mlp_choose_layout_subtitle'))
        .fontSize($r('app.float.text_sz_medium'))
        .fontColor($r('app.color.layout_picker_on_surface'))
        .width('100%')
        .visibility(this.descriptionVisible ? Visibility.Visible : Visibility.Hidden)
        .textAlign(TextAlign.Start)
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding({
      left: $r('app.float.margin_extra_large'),
      right: $r('app.float.margin_extra_large')
    })
  }
}