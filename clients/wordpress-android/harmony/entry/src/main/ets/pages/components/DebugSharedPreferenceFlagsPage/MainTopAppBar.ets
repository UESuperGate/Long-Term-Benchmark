@ComponentV2
export struct MainTopAppBar {
  @Param title: ResourceStr = '';
  @Event onNavigationIconClick: () => void = () => {};

  build() {
    Row() {
      Image($r('app.media.abc_ic_ab_back_material'))
        .width(48)
        .height(48)
        .padding(12)
        .onClick(() => this.onNavigationIconClick())
      Text(this.title).layoutWeight(1).fontSize(22)
    }
    .width('100%')
    .height(64)
    .justifyContent(FlexAlign.Start)
  }
}
