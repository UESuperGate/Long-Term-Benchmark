import { MlpCategoryChipUi } from '../../model/ModalLayoutPickerDialog/MlpTypes';

@ComponentV2
export struct MlpCategoryChip {
  @Param chip: MlpCategoryChipUi = new MlpCategoryChipUi();
  @Event onTap: (slug: string) => void = (_slug: string) => {};

  build() {
    Row() {
      if (this.chip.selected) {
        Image($r('app.media.ic_done_white_24dp'))
          .width($r('app.float.mlp_categories_emoji_size'))
          .height($r('app.float.mlp_categories_emoji_size'))
          .fillColor($r('app.color.white'))
          .margin({ right: $r('app.float.margin_small') })
      } else {
        Text(this.chip.emoji)
          .fontSize($r('app.float.mlp_categories_emoji_size'))
          .margin({ right: $r('app.float.margin_small') })
      }
      Text(this.chip.title)
        .fontSize($r('app.float.text_sz_medium'))
        .fontColor(this.chip.selected ? $r('app.color.white') :
          $r('app.color.layout_picker_on_surface'))
    }
    .height($r('app.float.mlp_layouts_category_height'))
    .padding({
      left: $r('app.float.mlp_category_horizontal_margin'),
      right: $r('app.float.mlp_category_horizontal_margin')
    })
    .margin({ right: $r('app.float.mlp_categories_margin') })
    .backgroundColor(this.chip.selected ?
      $r('app.color.accent_50') : $r('app.color.mlp_categories_button_background'))
    .borderRadius($r('app.float.mlp_layouts_category_radius'))
    .justifyContent(FlexAlign.Start)
    .onClick(() => this.onTap(this.chip.slug))
    .accessibilityText(this.chip.title)
    .accessibilityDescription(this.chip.title)
  }
}