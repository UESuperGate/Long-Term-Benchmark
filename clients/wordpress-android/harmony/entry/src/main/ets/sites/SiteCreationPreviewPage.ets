@ComponentV2
export struct SiteCreationPreviewPage {
  @Event onNavigate: (name: string) => void = () => {};

  build() {
    Column() {
      // The page migration unit replaces this shell-child placeholder.
    }
    .width('100%')
    .height('100%')
  }
}
