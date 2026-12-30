// Implementation: HomePage
// libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/atomic/pages/HeaderFooterPage.kt
@ComponentV2
export struct ElementHeaderFooterPage {
  @Param contentPadding?: Padding = undefined
  @Param containerColor: ResourceColor = $r('app.color.compound_bg_canvas_default')
  @Param isScrollable: boolean = false
  @BuilderParam backdropBuilder?: () => void
  @BuilderParam topBar?: () => void
  @BuilderParam header?: () => void
  @BuilderParam footer?: () => void
  @BuilderParam content?: () => void

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      if (this.backdropBuilder) { this.backdropBuilder() }
      Column() {
        if (this.topBar) { this.topBar() }
        Column() {
          if (this.header) { this.header() }
          if (this.isScrollable) {
            Scroll() {
              Column() { if (this.content) { this.content() } }.width('100%')
            }.layoutWeight(1).align(Alignment.TopStart)
          } else {
            Column() { if (this.content) { this.content() } }.width('100%').layoutWeight(1)
          }
          if (this.footer) { this.footer() }
        }.padding(this.contentPadding ?? { left: 20, right: 20, bottom: 16 }).layoutWeight(1).width('100%')
      }.width('100%').height('100%')
    }.width('100%').height('100%').backgroundColor(this.containerColor)
  }
}
