/** preview_mode_popup_menu_item.xml row for PreviewModeMenuAdapter. */
@ComponentV2
export struct PreviewModeMenuItem {
  @Param label: Resource = $r('app.string.web_preview_mobile');
  @Param selected: boolean = false;
  @Event onItemClick: () => void = () => {};

  build() {
    Row() {
      Text(this.label)
        .fontSize($r('app.float.text_sz_small'))
        .fontColor($r('app.color.colorPrimary'))
        .layoutWeight(1)
        .margin({ right: $r('app.float.margin_large') })
      Image($r('app.media.ic_checkmark_white_24dp'))
        .width(24)
        .height(24)
        .fillColor($r('app.color.colorPrimary'))
        .visibility(this.selected ? Visibility.Visible : Visibility.Hidden)
    }
    .width('100%')
    .height($r('app.float.menu_item_height'))
    .padding({
      left: $r('app.float.menu_item_margin'),
      right: $r('app.float.menu_item_margin')
    })
    .alignItems(VerticalAlign.Center)
    .justifyContent(FlexAlign.Start)
    .onClick(() => this.onItemClick())
  }
}