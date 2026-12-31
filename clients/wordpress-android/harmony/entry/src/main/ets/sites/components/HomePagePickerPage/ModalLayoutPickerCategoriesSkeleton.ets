@ComponentV2
export struct ModalLayoutPickerCategoriesSkeleton {
  build() {
    Row({ space: 8 }) {
      ForEach([0, 1, 2], (idx: number) => {
        Row()
          .width(72)
          .height(32)
          .borderRadius(16)
          .backgroundColor($r('app.color.gray_10'))
      }, (idx: number) => `cat-skel-${idx}`)
    }
    .width('100%')
    .height($r('app.float.mlp_categories_bar_height'))
    .padding({ left: 16, right: 16 })
  }
}