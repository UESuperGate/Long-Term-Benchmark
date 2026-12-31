// Android wp_simple_list_item_1.xml uses a small list row and divider.
@ComponentV2
export struct SimpleListItem {
  @Param label: string = '';
  @Event onSelect: () => void = () => {};
  build() {
    Column() {
      Text(this.label).width('100%').constraintSize({ minHeight: 48 }).fontSize(16)
        .padding({ left: 16, right: 16 }).onClick(() => this.onSelect())
      Divider().strokeWidth(1).color($r('app.color.gray_10'))
    }.width('100%').alignItems(HorizontalAlign.Start)
  }
}
