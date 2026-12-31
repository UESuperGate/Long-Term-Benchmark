import { FeatureAnnouncementItemModel } from '../../model/FeatureAnnouncementDialog/FeatureAnnouncementTypes';

@ComponentV2
export struct FeatureAnnouncementListItem {
  @Param item: FeatureAnnouncementItemModel = new FeatureAnnouncementItemModel();

  @Builder
  private featureIcon() {
    if (this.item.iconUrl.length > 0) {
      Image(this.item.iconUrl)
        .width('100%')
        .height('100%')
        .borderRadius($r('app.float.feature_announcement_icon_size'))
        .objectFit(ImageFit.Cover)
    } else {
      Image($r('app.media.ic_plans_white_24dp'))
        .width(24)
        .height(24)
    }
  }

  build() {
    Row() {
      Stack({ alignContent: Alignment.Center }) {
        this.featureIcon()
      }
      .width($r('app.float.feature_announcement_icon_size'))
      .height($r('app.float.feature_announcement_icon_size'))

      Column() {
        Text(this.item.title)
          .fontSize($r('app.float.text_sz_medium'))
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.m3_sys_color_light_on_surface'))
          .width('100%')
        Text(this.item.subtitle)
          .fontSize($r('app.float.text_sz_medium'))
          .fontColor($r('app.color.m3_sys_color_light_on_surface_variant'))
          .width('100%')
      }
      .layoutWeight(1)
      .margin({ left: $r('app.float.margin_extra_large') })
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .alignItems(VerticalAlign.Center)
    .margin({ bottom: $r('app.float.margin_extra_medium_large') })
  }
}