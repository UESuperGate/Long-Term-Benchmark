import { PrepublishingHomeHeaderModel } from '../../model/PrepublishingHomePage/PrepublishingHomeModels';
import { BottomSheetHandleView } from './BottomSheetHandleView';

const MOCK_SITE_ICON_URL: string = 'https://s0.wp.com/i/webclip/mipmap-2x.png';

// prepublishing_home_header_list_item.xml
@ComponentV2
export struct PrepublishingHomeHeader {
  @Param header: PrepublishingHomeHeaderModel = {
    rowKind: 0,
    rowId: '',
    siteName: '',
    siteIconUrl: MOCK_SITE_ICON_URL
  };

  build() {
    Column() {
      BottomSheetHandleView()
      Row() {
        Stack({ alignContent: Alignment.Center }) {
          Image(this.header.siteIconUrl.length > 0 ? this.header.siteIconUrl : MOCK_SITE_ICON_URL)
            .width('100%')
            .height('100%')
            .objectFit(ImageFit.Cover)
        }
        .width($r('app.float.min_touch_target_sz'))
        .height($r('app.float.min_touch_target_sz'))
        .borderRadius($r('app.float.prepublishing_site_blavatar_corner_radius'))
        .clip(true)

        Column() {
          Text($r('app.string.prepublishing_nudges_home_header_publishing_to'))
            .fontSize(10)
            .fontWeight(FontWeight.Medium)
            .letterSpacing(1.5)
            .fontColor($r('app.color.neutral_30'))
            .textCase(TextCase.UpperCase)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
          Text(this.header.siteName)
            .fontSize(16)
            .fontColor($r('app.color.chucker_color_on_surface'))
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        .layoutWeight(1)
        .margin({ left: $r('app.float.margin_medium') })
        .alignItems(HorizontalAlign.Start)
      }
      .width('100%')
      .padding({
        top: $r('app.float.margin_extra_large'),
        bottom: $r('app.float.margin_extra_large'),
        left: $r('app.float.margin_extra_large'),
        right: $r('app.float.margin_extra_large')
      })
      .alignItems(VerticalAlign.Center)
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }
}