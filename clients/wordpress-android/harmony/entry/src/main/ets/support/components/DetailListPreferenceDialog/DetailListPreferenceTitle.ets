/** detail_list_preference_title.xml — custom MaterialAlertDialog title (DetailListPreference.java:114-122). */
@ComponentV2
export struct DetailListPreferenceTitle {
  @Param title: ResourceStr = '';

  build() {
    Row() {
      Text(this.title)
        .fontSize(20)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.prepublishing_action_type_enabled_color'))
        .opacity(0.87)
        .textAlign(TextAlign.Start)
        .width('100%')
    }
    .width('100%')
    .justifyContent(FlexAlign.Start)
    .alignItems(VerticalAlign.Center)
    .padding({
      top: $r('app.float.margin_extra_medium_large'),
      bottom: $r('app.float.margin_extra_medium_large'),
      left: $r('app.float.margin_extra_medium_large'),
      right: $r('app.float.margin_extra_medium_large')
    })
  }
}