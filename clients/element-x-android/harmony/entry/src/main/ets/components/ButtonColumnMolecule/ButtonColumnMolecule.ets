// libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/atomic/molecules/ButtonColumnMolecule.kt
@ComponentV2
export struct ElementButtonColumnMolecule {
  @BuilderParam content: () => void

  build() {
    Column({ space: 16 }) {
      this.content()
    }.width('100%')
  }
}
