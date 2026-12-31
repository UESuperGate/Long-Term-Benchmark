import { LayoutListItem } from '../../model/HomePagePickerPage/LayoutPickerTypes';

@ComponentV2
export struct LayoutPickerCard {
  @Param item: LayoutListItem = new LayoutListItem();
  @Param cardWidth: Length = '100%';
  @Param cardHeight: Length = '100%';
  @Event onTap: (slug: string) => void = (_slug: string) => {};

  build() {
    Column() {
      Text(this.item.title)
        .fontSize(14)
        .fontColor($r('app.color.layout_picker_on_surface'))
        .maxLines(2)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
    }
    .width(this.cardWidth)
    .height(this.cardHeight)
    .justifyContent(FlexAlign.Center)
    .padding(8)
    .backgroundColor(this.item.selected ?
      $r('app.color.layout_picker_selected_background') : $r('app.color.layout_picker_card_background'))
    .borderRadius(4)
    .onClick(() => this.onTap(this.item.slug))
  }
}