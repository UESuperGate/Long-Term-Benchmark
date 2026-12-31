import { PostSocialConnectionModel } from '../../model/PrepublishingSocialPage/PrepublishingSocialModels';

// PostSocialConnectionItem.kt
@ComponentV2
export struct PostSocialConnectionRow {
  @Param connection: PostSocialConnectionModel = new PostSocialConnectionModel(0, '', $r('app.media.ic_social_generic'), false, true);
  @Event onSharingChange: (enabled: boolean) => void = (_enabled: boolean) => {};

  build() {
    Row() {
      Image(this.connection.icon)
        .width(28)
        .height(28)
        .objectFit(ImageFit.Fill)
        .opacity(this.connection.rowEnabled ? 1 : 0.38)
        .grayscale(this.connection.rowEnabled ? 0 : 1)

      Text(this.connection.externalName)
        .margin({ left: $r('app.float.margin_extra_large') })
        .layoutWeight(1)
        .fontSize(16)
        .fontWeight(FontWeight.Medium)
        .letterSpacing(0.15)
        .fontColor($r('app.color.chucker_color_on_surface'))
        .opacity(this.connection.rowEnabled ? 1 : 0.38)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })

      Toggle({ type: ToggleType.Switch, isOn: this.connection.isSharingEnabled })
        .enabled(this.connection.rowEnabled)
        .onChange((value: boolean) => this.onSharingChange(value))
    }
    .width('100%')
    .justifyContent(FlexAlign.Start)
    .alignItems(VerticalAlign.Center)
    .padding({
      left: $r('app.float.margin_extra_large'),
      right: $r('app.float.margin_extra_large'),
      top: $r('app.float.margin_medium_large'),
      bottom: $r('app.float.margin_medium_large')
    })
    .clickEffect({ level: ClickEffectLevel.LIGHT })
    .onClick(() => {
      if (this.connection.rowEnabled) {
        this.onSharingChange(!this.connection.isSharingEnabled);
      }
    })
  }
}