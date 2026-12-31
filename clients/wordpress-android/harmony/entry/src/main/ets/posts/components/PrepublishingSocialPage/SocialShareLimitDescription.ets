// DescriptionText in PostSocialSharingItem.kt (PrepublishingSocialScreen.kt:34-38)
@ComponentV2
export struct SocialShareLimitDescription {
  @Param descriptionText: string = '';
  @Param isLowOnShares: boolean = false;

  build() {
    Row() {
      if (this.isLowOnShares) {
        Image($r('app.media.ic_notice_white_24dp'))
          .width(24)
          .height(24)
          .fillColor($r('app.color.yellow_50'))
          .margin({ right: $r('app.float.margin_small') })
      }
      Text(this.descriptionText)
        .layoutWeight(1)
        .fontSize(16)
        .fontWeight(FontWeight.Medium)
        .letterSpacing(0.15)
        .fontColor(this.isLowOnShares ? $r('app.color.yellow_50') : $r('app.color.chucker_color_on_surface'))
        .opacity(this.isLowOnShares ? 1 : 0.87)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
    }
    .width('100%')
    .justifyContent(FlexAlign.Start)
    .alignItems(VerticalAlign.Center)
    .padding($r('app.float.margin_extra_large'))
  }
}