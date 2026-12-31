import {
  JetpackSocialCardKind,
  PrepublishingSocialModel
} from '../../model/PrepublishingHomePage/PrepublishingHomeModels';

// prepublishing_home_compose_item.xml, PostSocialSharingItem.kt, PrepublishingHomeSocialNoConnectionsItem.kt
@ComponentV2
export struct PrepublishingHomeSocialRow {
  @Param social: PrepublishingSocialModel = {
    rowKind: 3,
    rowId: '',
    cardKind: JetpackSocialCardKind.HIDDEN,
    showBottomDivider: true
  };
  @Param onCardTap: () => void = () => {};
  @Param onConnectProfiles: () => void = () => {};
  @Param onNotNow: () => void = () => {};

  @Builder
  loadedSocialIcons() {
    Row() {
      if (this.social.loaded !== undefined) {
        ForEach([0, 1, 2, 3, 4], (index: number) => {
          if (index < this.social.loaded!.iconCount) {
            Column()
              .width(36)
              .height(36)
              .borderRadius(18)
              .backgroundColor($r('app.color.colorPrimary'))
              .margin({ left: index > 0 ? -8 : 0 })
          }
        }, (index: number) => `loaded-icon-${index}-${this.social.loaded!.iconCount}`)
      }
    }
  }

  @Builder
  noConnectionIcons() {
    Row() {
      ForEach([0, 1, 2, 3, 4], (index: number) => {
        Column()
          .width(36)
          .height(36)
          .borderRadius(18)
          .backgroundColor($r('app.color.colorPrimary'))
          .margin({ left: index > 0 ? -8 : 0 })
      }, (index: number) => `nc-icon-${index}`)
    }
  }

  build() {
    Column() {
      if (this.social.cardKind === JetpackSocialCardKind.LOADING) {
        Column()
          .width('100%')
          .height(1)
      } else if (this.social.cardKind === JetpackSocialCardKind.LOADED && this.social.loaded !== undefined) {
        Column() {
          Row() {
            Column() {
              Text(this.social.loaded.title)
                .fontSize(16)
                .fontWeight(FontWeight.Medium)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
              if (this.social.loaded.description.length > 0) {
                Text(this.social.loaded.description)
                  .margin({ top: 4 })
                  .fontSize(14)
                  .fontColor($r('app.color.neutral_30'))
                  .maxLines(2)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
              }
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Start)
            if (this.social.loaded.iconCount > 0) {
              this.loadedSocialIcons()
            }
          }
          .width('100%')
          .alignItems(VerticalAlign.Center)
        }
        .width('100%')
        .padding($r('app.float.margin_extra_large'))
        .onClick(() => this.onCardTap())
      } else if (this.social.cardKind === JetpackSocialCardKind.NO_CONNECTIONS) {
        Column() {
          this.noConnectionIcons()
          Text($r('app.string.prepublishing_nudges_social_new_connection_text'))
            .margin({ top: $r('app.float.margin_extra_large') })
            .fontSize(16)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.neutral_30'))
            .width('100%')
          Row() {
            Text($r('app.string.prepublishing_nudges_social_new_connection_cta'))
              .fontSize(14)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.colorPrimary'))
              .layoutWeight(1)
              .onClick(() => this.onConnectProfiles())
            Text($r('app.string.button_not_now'))
              .fontSize(14)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.colorPrimary'))
              .onClick(() => this.onNotNow())
          }
          .width('100%')
          .margin({ top: $r('app.float.margin_medium') })
          .justifyContent(FlexAlign.SpaceBetween)
          .alignItems(VerticalAlign.Center)
        }
        .width('100%')
        .padding($r('app.float.margin_extra_large'))
        .alignItems(HorizontalAlign.Start)
      }
      if (this.social.showBottomDivider) {
        Divider()
          .strokeWidth(1)
          .color($r('app.color.neutral_30'))
          .opacity(0.2)
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }
}