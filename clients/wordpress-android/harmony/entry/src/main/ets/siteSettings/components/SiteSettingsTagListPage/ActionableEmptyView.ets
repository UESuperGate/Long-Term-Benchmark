// Based on actionable_empty_view.xml. Empty values hide optional elements.
@ComponentV2
export struct ActionableEmptyView {
  @Param image: ResourceStr = '';
  @Param title: ResourceStr = '';
  @Param subtitle: ResourceStr = '';
  @Param button: ResourceStr = '';
  @Param bottomImage: ResourceStr = '';
  @Param loading: boolean = false;
  @Event onAction: () => void = () => {};

  build() {
    Scroll() {
      Column() {
        if (this.image !== '') {
          Image(this.image).objectFit(ImageFit.Contain).margin({ top: 16, bottom: 16 })
            .accessibilityText($r('app.string.content_description_empty_view'))
            .accessibilityDescription($r('app.string.content_description_empty_view'))
        }
        if (this.title !== '') { Text(this.title).textAlign(TextAlign.Center).fontSize(20) }
        if (this.subtitle !== '') { Text(this.subtitle).textAlign(TextAlign.Center).fontSize(16) }
        if (this.button !== '') {
          Button(this.button).margin({ bottom: 16 }).onClick(() => { this.onAction(); })
        }
        if (this.bottomImage !== '') { Image(this.bottomImage).objectFit(ImageFit.Contain).margin({ top: 16 }) }
        if (this.loading) { LoadingProgress().width(48).height(48).margin({ bottom: 16 }) }
      }.width('100%').alignItems(HorizontalAlign.Center)
    }.width('100%').align(Alignment.TopStart)
  }
}
