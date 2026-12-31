import { PrepublishingCategoriesListItem } from '../../model/PrepublishingCategoriesPage/PrepublishingCategoriesModels';

// prepublishing_categories_row.xml, MainBottomSheetRowLayout, PrepublishingCategoriesViewHolder.kt
@ComponentV2
export struct PrepublishingCategoryRow {
  @Param item: PrepublishingCategoriesListItem = {
    categoryNode: { categoryId: 0, parentId: 0, name: '', level: 0 },
    checked: false
  };
  @Event onToggle: () => void = () => {};

  private unescapeHtml(value: string): string {
    return value
      .replace(/&#(\d+);/g, (match: string, code: string) => String.fromCodePoint(Number.parseInt(code, 10)))
      .replace(/&lt;/g, '<')
      .replace(/&gt;/g, '>')
      .replace(/&quot;/g, '"')
      .replace(/&nbsp;/g, '\u00A0')
      .replace(/&amp;/g, '&');
  }

  build() {
  // Row padding from MainBottomSheetRowLayout; text inset from ViewHolder (margin_extra_large * level, margin_large vertical)
    Row() {
      Text(this.unescapeHtml(this.item.categoryNode.name))
        .layoutWeight(1)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .fontSize(16)
        .letterSpacing(0.15)
        .fontColor($r('app.color.chucker_color_on_surface'))
        .opacity(0.87)
        .padding({
          left: 16 * this.item.categoryNode.level,
          top: $r('app.float.margin_large'),
          bottom: $r('app.float.margin_large'),
          right: $r('app.float.margin_extra_large')
        })

      Checkbox({ name: `prepublishing_cat_${this.item.categoryNode.categoryId}` })
        .select(this.item.checked)
        .onChange(() => this.onToggle())
    }
    .width('100%')
    .constraintSize({ minHeight: 48 })
    .padding({ left: $r('app.float.margin_extra_large'), right: $r('app.float.margin_extra_large') })
    .justifyContent(FlexAlign.Start)
    .alignItems(VerticalAlign.Center)
    .onClick(() => this.onToggle())
  }
}