@ComponentV2
export struct ModalLayoutPickerLayoutsSkeleton {
  build() {
    Column({ space: 16 }) {
      ForEach([0, 1], (row: number) => {
        Row({ space: 12 }) {
          ForEach([0, 1, 2], (col: number) => {
            Row()
              .width($r('app.float.mlp_layout_card_width'))
              .height($r('app.float.mlp_layout_card_height'))
              .borderRadius(4)
              .backgroundColor($r('app.color.gray_10'))
          }, (col: number) => `layout-skel-${row}-${col}`)
        }
      }, (row: number) => `layout-row-skel-${row}`)
    }
    .width('100%')
    .padding(16)
  }
}