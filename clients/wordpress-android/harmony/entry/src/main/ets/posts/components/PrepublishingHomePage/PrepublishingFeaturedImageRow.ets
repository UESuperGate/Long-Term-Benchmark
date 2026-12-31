import {
  FeaturedImageVisualState,
  PrepublishingFeaturedImageModel
} from '../../model/PrepublishingHomePage/PrepublishingHomeModels';

const MOCK_FEATURED_IMAGE_URI: string = 'https://s0.wp.com/i/blank.jpg';

// prepublishing_home_featured_image_item.xml; PopupMenu PrepublishingHomeViewHolder.kt:214-230
@ComponentV2
export struct PrepublishingFeaturedImageRow {
  @Param featured: PrepublishingFeaturedImageModel = {
    rowKind: 2,
    rowId: '',
    visualState: FeaturedImageVisualState.IMAGE_EMPTY,
    mediaUri: MOCK_FEATURED_IMAGE_URI
  };
  @Param menuRetryMode: boolean = false;
  @Param menuVisible: boolean = false;
  @Param onCardClick: () => void = () => {};
  @Param onMenuReplace: () => void = () => {};
  @Param onMenuRetry: () => void = () => {};
  @Param onMenuRemove: () => void = () => {};
  @Param onMenuDismiss: () => void = () => {};

  @Builder
  featuredImageMenu() {
    Menu() {
      if (this.menuRetryMode) {
        MenuItem({ content: $r('app.string.post_settings_retry_featured_image') })
          .onClick(() => this.onMenuRetry())
      } else {
        MenuItem({ content: $r('app.string.post_settings_choose_featured_image') })
          .onClick(() => this.onMenuReplace())
      }
      MenuItem({ content: $r('app.string.post_settings_remove_featured_image') })
        .onClick(() => this.onMenuRemove())
    }
  }

  @Builder
  retryOverlay() {
    Column() {
      Image($r('app.media.ic_refresh_white_24dp'))
        .width($r('app.float.post_settings_retry_image_size'))
        .height($r('app.float.post_settings_retry_image_size'))
      Text($r('app.string.editor_failed_to_insert_media_tap_to_retry'))
        .fontSize(14)
        .fontColor($r('app.color.white'))
        .textAlign(TextAlign.Center)
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
    .backgroundColor($r('app.color.black_translucent_50'))
    .hitTestBehavior(HitTestMode.Transparent)
  }

  @Builder
  progressOverlay() {
    Column() {
      LoadingProgress()
        .width(48)
        .height(48)
        .color($r('app.color.white'))
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
    .backgroundColor($r('app.color.black_translucent_50'))
    .hitTestBehavior(HitTestMode.Transparent)
  }

  build() {
    Column() {
      Text($r('app.string.post_settings_featured_image'))
        .fontSize(16)
        .letterSpacing(0.15)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.chucker_color_on_surface'))
        .margin({ bottom: $r('app.float.margin_medium') })
      Stack({ alignContent: Alignment.TopStart }) {
        Column()
          .width('100%')
          .constraintSize({ minHeight: $r('app.float.post_settings_featured_image_height_min') })
          .borderRadius(12)
          .backgroundColor($r('app.color.neutral_30'))
          .opacity(0.08)
          .hitTestBehavior(HitTestMode.None)
        if (this.isPlaceholderVisible()) {
          Column() {
            Image($r('app.media.ic_image_multiple_white_24dp'))
              .width($r('app.float.avatar_sz_medium'))
              .height($r('app.float.avatar_sz_medium'))
              .fillColor($r('app.color.colorPrimary'))
            Text($r('app.string.post_settings_set_featured_image'))
              .margin({ top: $r('app.float.margin_small') })
              .fontSize(16)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.colorPrimary'))
          }
          .width('100%')
          .padding($r('app.float.margin_extra_large'))
          .alignItems(HorizontalAlign.Center)
        }
        if (this.isRemoteOrLocalImageVisible()) {
          Image(this.featured.mediaUri)
            .width('100%')
            .constraintSize({
              minHeight: $r('app.float.post_settings_featured_image_height_min'),
              maxHeight: $r('app.float.post_settings_featured_image_height_max')
            })
            .objectFit(ImageFit.Cover)
        }
      }
      .width('100%')
      .constraintSize({ minHeight: $r('app.float.post_settings_featured_image_height_min') })
      .overlay(this.featured.visualState === FeaturedImageVisualState.IMAGE_UPLOAD_FAILED ?
        this.retryOverlay() : null)
      .overlay(this.featured.visualState === FeaturedImageVisualState.IMAGE_UPLOAD_IN_PROGRESS ?
        this.progressOverlay() : null)
      .bindMenu(this.menuVisible, this.featuredImageMenu(), {
        onDisappear: () => this.onMenuDismiss()
      })
      .onClick(() => this.onCardClick())
    }
    .width('100%')
    .padding({
      left: $r('app.float.margin_extra_large'),
      right: $r('app.float.margin_extra_large'),
      top: $r('app.float.margin_extra_large'),
      bottom: $r('app.float.margin_extra_large')
    })
    .alignItems(HorizontalAlign.Start)
  }

  private isPlaceholderVisible(): boolean {
    if (this.featured.visualState === FeaturedImageVisualState.IMAGE_EMPTY) {
      return true;
    }
    const hasUri: boolean = this.featured.mediaUri.length > 0;
    if (!hasUri) {
      return true;
    }
    return false;
  }

  private isRemoteOrLocalImageVisible(): boolean {
    if (this.featured.mediaUri.length === 0) {
      return false;
    }
    if (this.featured.visualState === FeaturedImageVisualState.REMOTE_IMAGE_LOADING) {
      return true;
    }
    if (this.featured.visualState === FeaturedImageVisualState.REMOTE_IMAGE_SET) {
      return true;
    }
    if (this.featured.visualState === FeaturedImageVisualState.IMAGE_UPLOAD_IN_PROGRESS) {
      return true;
    }
    if (this.featured.visualState === FeaturedImageVisualState.IMAGE_UPLOAD_FAILED) {
      return true;
    }
    return false;
  }
}