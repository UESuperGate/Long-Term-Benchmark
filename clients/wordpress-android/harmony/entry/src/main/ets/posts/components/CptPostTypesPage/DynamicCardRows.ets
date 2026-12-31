import { DynamicCardRow } from './DynamicCardRowsModels';

// DynamicCardRows.kt:20-56. Shared dashboard rows for later page owners.
@ComponentV2
export struct DynamicCardRows {
  @Param rows: DynamicCardRow[] = [];

  build() {
    Column({ space: 8 }) {
      ForEach(this.rows, (row: DynamicCardRow) => {
        Row() {
          if (row.iconUrl) {
            Image(row.iconUrl)
              .width(48)
              .height(48)
              .objectFit(ImageFit.Contain)
              .backgroundColor($r('app.color.gray_30'))
          }
          Column() {
            if (row.title) {
              Text(row.title)
                .fontSize(16)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.black'))
            }
            if (row.description) {
              Text(row.description)
                .fontSize(14)
                .fontColor($r('app.color.gray_30'))
            }
          }
          .alignItems(HorizontalAlign.Start)
          .padding({ left: row.iconUrl ? 12 : 0 })
        }
        .alignItems(VerticalAlign.Center)
      }, (row: DynamicCardRow) => `${row.iconUrl ?? ''}|${row.title ?? ''}|${row.description ?? ''}`)
    }
    .padding({ top: 8, left: 16, right: 16 })
    .alignItems(HorizontalAlign.Start)
  }
}
