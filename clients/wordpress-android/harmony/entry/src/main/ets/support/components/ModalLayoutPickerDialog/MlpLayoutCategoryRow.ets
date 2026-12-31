import { LayoutCategoryUi, LayoutListItem } from '../../../sites/model/HomePagePickerPage/LayoutPickerTypes';
import { LayoutPickerCard } from '../../../sites/components/HomePagePickerPage/LayoutPickerCard';

@ComponentV2
export struct MlpLayoutCategoryRow {
  @Param category: LayoutCategoryUi = new LayoutCategoryUi();
  @Event onLayoutTap: (slug: string) => void = (_slug: string) => {};

  build() {
    Column() {
      Divider()
        .width('100%')
        .height($r('app.float.mlp_layouts_line_separator_height'))
        .color($r('app.color.gray_20'))

      if (this.category.isRecommended) {
        Text($r('app.string.hpp_recommended_subtitle'))
          .width('100%')
          .fontSize($r('app.float.text_sz_large'))
          .fontColor($r('app.color.layout_picker_on_surface'))
          .margin({
            top: $r('app.float.margin_extra_large'),
            bottom: $r('app.float.hpp_recommended_subtitle_margin')
          })
          .textAlign(TextAlign.Start)
      }

      Text(this.category.description)
        .width('100%')
        .fontSize($r('app.float.text_sz_large'))
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.layout_picker_on_surface'))
        .textAlign(TextAlign.Start)

      List({ space: 0 }) {
        ForEach(this.category.layouts, (layout: LayoutListItem) => {
          ListItem() {
            LayoutPickerCard({
              item: layout,
              cardWidth: $r('app.float.mlp_layout_card_width'),
              cardHeight: $r('app.float.mlp_layout_card_height'),
              onTap: (slug: string) => this.onLayoutTap(slug)
            })
          }
        }, (layout: LayoutListItem) => `${layout.slug}-${layout.selected}`)
      }
      .listDirection(Axis.Horizontal)
      .width('100%')
      .layoutWeight(1)
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring)
      .padding({
        left: $r('app.float.mlp_layout_card_padding_start'),
        right: $r('app.float.mlp_layout_card_padding_end')
      })
    }
    .width('100%')
    .height($r('app.float.mlp_layouts_row_height'))
    .alignItems(HorizontalAlign.Start)
    .padding({
      left: $r('app.float.mlp_layout_card_margin_start'),
      right: $r('app.float.mlp_layout_card_margin_end')
    })
  }
}