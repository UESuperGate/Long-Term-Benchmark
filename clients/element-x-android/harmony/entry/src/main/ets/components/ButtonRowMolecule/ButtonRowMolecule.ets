// libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/atomic/molecules/ButtonRowMolecule.kt
@ComponentV2
export struct ElementButtonRowMolecule {
  @BuilderParam content: () => void
  @Param horizontalArrangement: FlexAlign = FlexAlign.SpaceBetween
  @Param verticalAlignment: VerticalAlign = VerticalAlign.Top

  build() {
    Row() {
      this.content()
    }.width('100%').alignItems(this.verticalAlignment).justifyContent(this.horizontalArrangement)
  }
}
