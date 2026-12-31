import { BadgeGrid } from './components/SelectFeaturedBadgePage/BadgeGrid';
import { Badge } from './model/SelectFeaturedBadgePage/Badge';
import { SelectFeaturedBadgePageViewModel } from './viewmodel/SelectFeaturedBadgePageViewModel';

@Builder
export function SelectFeaturedBadgePageBuilder() {
  SelectFeaturedBadgePage()
}

@ComponentV2
export struct SelectFeaturedBadgePage {
  private pathStack: NavPathStack = new NavPathStack();
  @Local private model: SelectFeaturedBadgePageViewModel = new SelectFeaturedBadgePageViewModel();

  @Builder
  badgeImage64(badge: Badge) {
  // TODO(data-layer): Replace with shared BadgeImage64 once available.
    Circle()
      .width(64)
      .height(64)
      .fill($r('app.color.signal_colorSurface5'))
  }

  @Builder
  avatarPreview() {
    Stack({ alignContent: Alignment.TopStart }) {
  // TODO(data-layer): Replace with shared AvatarImage for Recipient.self().
      Circle()
        .width('100%')
        .height('100%')
        .fill($r('app.color.signal_colorSurface5'))
      if (this.model.selectedBadge !== null) {
        Stack({ alignContent: Alignment.BottomEnd }) {
  // TODO(data-layer): Replace with shared BadgeImageLarge.
          Circle()
            .width(32)
            .height(32)
            .fill($r('app.color.signal_light_colorPrimary'))
        }
        .width('100%')
        .height('100%')
      }
    }
    .width(80)
    .height(80)
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.TopStart }) {
        Column() {
          Row() {
            Image($r('app.media.symbol_arrow_start_24'))
              .width(24)
              .height(24)
              .fillColor($r('app.color.signal_colorOnSurface'))
              .accessibilityDescription($r('app.string.DefaultTopAppBar__navigate_up_content_description'))
              .onClick(() => this.pathStack.pop())
            Text($r('app.string.SelectFeaturedBadgeScreen__featured_badge'))
              .fontSize(22)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.signal_colorOnSurface'))
              .margin({ left: 16 })
              .layoutWeight(1)
          }
          .width('100%')
          .height(64)
          .padding({ left: 16, right: 16 })
          .alignItems(VerticalAlign.Center)
          .justifyContent(FlexAlign.Start)

          Column() {
            Column() {
              this.avatarPreview()
            }
            .width('100%')
            .padding({ bottom: 16 })
            .alignItems(HorizontalAlign.Center)

            Scroll() {
              Column() {
                Text($r('app.string.SelectFeaturedBadgeFragment__select_a_badge'))
                  .fontSize(14)
                  .fontWeight(FontWeight.Medium)
                  .fontColor($r('app.color.signal_colorOnSurface'))
                  .width('100%')
                  .padding({
                    left: $r('app.float.gutter'),
                    right: $r('app.float.gutter'),
                    top: 16,
                    bottom: 12
                  })
                  .gesture(
                    LongPressGesture({ repeat: false }).onAction(() => {
                      this.model.simulateSaveFailureForPreview();
                    })
                  )

                BadgeGrid({
                  badges: this.model.badges,
                  selectedBadge: this.model.selectedBadge,
                  onBadgeClick: (badge: Badge) => this.model.onBadgeClicked(badge),
                  badgeImage: this.badgeImage64
                })
              }
              .width('100%')
              .alignItems(HorizontalAlign.Start)
            }
            .width('100%')
            .layoutWeight(1)
            .align(Alignment.TopStart)
            .padding({ bottom: 88 })
          }
          .width('100%')
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Start)
        }
        .width('100%')
        .height('100%')

        Stack({ alignContent: Alignment.BottomEnd }) {
          Button({ type: ButtonType.Normal }) {
            Text($r('app.string.SelectFeaturedBadgeScreen__save'))
          }
          .enabled(this.model.canSave())
          .padding({ left: 24, right: 24, top: 12, bottom: 12 })
          .margin({ right: 16, bottom: 16 })
          .onClick(() => {
            if (this.model.save()) {
              this.pathStack.pop();
            }
          })
        }
        .width('100%')
        .height('100%')
        .hitTestBehavior(HitTestMode.Transparent)

        if (this.model.snackbar !== 'none') {
          Stack({ alignContent: Alignment.Bottom }) {
            Text($r('app.string.SelectFeaturedBadgeFragment__failed_to_update_profile'))
              .fontSize(14)
              .fontColor($r('app.color.signal_colorOnSurfaceInverse'))
              .backgroundColor($r('app.color.design_snackbar_background_color'))
              .padding({ left: 16, right: 16, top: 12, bottom: 12 })
              .borderRadius(4)
              .margin({ left: 16, right: 16, bottom: 96 })
              .onClick(() => this.model.dismissSnackbar())
          }
          .width('100%')
          .height('100%')
          .hitTestBehavior(HitTestMode.Transparent)
        }
      }
      .width('100%')
      .height('100%')
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.signal_colorBackground'))
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
    })
  }
}