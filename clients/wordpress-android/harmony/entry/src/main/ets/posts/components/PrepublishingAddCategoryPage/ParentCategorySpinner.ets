import { PrepublishingCategoryNode } from '../../model/PrepublishingAddCategoryPage/PrepublishingAddCategoryModels';

// add_category.xml:43-50 AppCompatSpinner + ParentCategorySpinnerAdapter.java + categories_row_parent.xml.
@ComponentV2
export struct ParentCategorySpinner {
  @Param categories: PrepublishingCategoryNode[] = [];
  @Param selectedPosition: number = 0;
  @Event onSelect: (position: number) => void = () => {};
  @Local expanded: boolean = false;
  @Local anchorWidth: number = 0;

  // StringEscapeUtils.unescapeHtml4 for the entities the WordPress API emits in term names
  private unescapeHtml(value: string): string {
    return value
      .replace(/&#(\d+);/g, (match: string, code: string) => String.fromCodePoint(Number.parseInt(code, 10)))
      .replace(/&lt;/g, '<')
      .replace(/&gt;/g, '>')
      .replace(/&quot;/g, '"')
      .replace(/&nbsp;/g, '\u00A0')
      .replace(/&amp;/g, '&');
  }

  private label(position: number): ResourceStr {
    if (position < 0 || position >= this.categories.length) {
      return '';
    }
    const node: PrepublishingCategoryNode = this.categories[position];
    return node.categoryId === 0 ? $r('app.string.top_level_category_name') : this.unescapeHtml(node.name);
  }

  // Drop-down rows: 40dp high, start padding 16dp * (level + 1), end padding 16dp (ParentCategorySpinnerAdapter.java:47-59)
  @Builder
  dropDown() {
    List() {
      ForEach(this.categories, (node: PrepublishingCategoryNode, index: number) => {
        ListItem() {
          Text(this.label(index))
            .width('100%')
            .height($r('app.float.category_parent_spinner_row_height'))
            .padding({ left: 16 * (node.level + 1), right: 16 })
            .fontSize(16)
            .letterSpacing(0.5)
            .textAlign(TextAlign.Start)
            .fontColor($r('app.color.chucker_color_on_surface'))
            .opacity(0.6)
        }
        .onClick(() => {
          this.expanded = false;
          this.onSelect(index);
        })
      }, (node: PrepublishingCategoryNode) => `${node.categoryId}-${node.level}-${node.name}`)
    }
    .width(this.anchorWidth)
    .constraintSize({ maxHeight: '60%' })
    .scrollBar(BarState.Auto)
  }

  build() {
    Row() {
      // Closed row: categories_row_parent.xml, 4dp side padding, wpColorOnSurfaceMedium
      Text(this.label(this.selectedPosition))
        .layoutWeight(1)
        .padding({ left: 4, right: 4 })
        .fontSize(16)
        .letterSpacing(0.5)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .fontColor($r('app.color.chucker_color_on_surface'))
        .opacity(0.6)
      // Spinner caret: 24dp icon centred in the 48dp end area, colorControlNormal
      Image($r('app.media.ic_arrow_drop_down_filled'))
        .width(24)
        .height(24)
        .margin({ left: 12, right: 12 })
        .fillColor($r('app.color.chucker_color_on_surface'))
        .opacity(0.6)
    }
    .width('100%')
    .height($r('app.float.category_parent_spinner_row_height'))
    .onAreaChange((oldValue: Area, newValue: Area) => {
      this.anchorWidth = Number(newValue.width);
    })
    .onClick(() => {
      this.expanded = true;
    })
    .bindMenu(this.expanded, this.dropDown(), {
      // The Android drop-down covers its anchor
      placement: Placement.BottomLeft,
      offset: { x: 0, y: -40 },
      enableArrow: false,
      borderRadius: 2,
      backgroundColor: $r('app.color.prepublishing_category_popup_background'),
      backgroundBlurStyle: BlurStyle.NONE,
      onDisappear: () => {
        this.expanded = false;
      }
    })
  }
}
