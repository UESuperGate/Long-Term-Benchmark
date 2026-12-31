@ComponentV2
export struct LoginPrologueRevampedPage {
  @Event onNavigate: (name: string) => void = () => {};
  @Event onWpComLogin: () => void = () => {};

  build() {
    Column() {
      // The page migration unit replaces this shell-child placeholder.
    }
    .width('100%')
    .height('100%')
  }
}
