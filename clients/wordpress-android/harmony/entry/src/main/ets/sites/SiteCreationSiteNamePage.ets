@ComponentV2
export struct SiteCreationSiteNamePage {
  @Event onNavigate: (name: string) => void = () => {};

  build() {
    Column() {
      // The page migration unit replaces this shell-child placeholder.
    }
    .width('100%')
    .height('100%')
  }
}
