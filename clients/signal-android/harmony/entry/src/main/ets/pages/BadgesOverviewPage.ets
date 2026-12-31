import { BadgeGrid } from './components/SelectFeaturedBadgePage/BadgeGrid';
import { ExpiredBadgeSheetContent } from './components/BadgesOverviewPage/ExpiredBadgeSheetContent';
import { ViewBadgeSheetContent } from './components/BadgesOverviewPage/ViewBadgeSheetContent';
import { Badge } from './model/SelectFeaturedBadgePage/Badge';
import { badgeModelToBadge } from './model/BadgesOverviewPage/BadgeModel';
import {
  BadgesOverviewPageViewModel,
  BadgesOverviewSnackbar,
  BadgesOverviewStage
} from './viewmodel/BadgesOverviewPageViewModel';

@Builder
export function BadgesOverviewPageBuilder() {
  BadgesOverviewPage();
}

@ComponentV2
export struct BadgesOverviewPage {
  private pathStack: NavPathStack = new NavPathStack();
  @Local private model: BadgesOverviewPageViewModel = new BadgesOverviewPageViewModel();
  @Local private showViewBadgeSheet: boolean = false;
  @Local private showExpiredBadgeSheet: boolean = false;

  @Builder
  badgeImage64(badge: Badge) {
    // TODO(data-layer): BadgeImage64(badge).
    Circle()
      .width(64)
      .height(64)
      .fill($r('app.color.signal_colorSurface5'))
  }

  @Builder
  viewBadgeSheet() {
    ViewBadgeSheetContent({
      badges: this.model.badges.map((b) => badgeModelToBadge(b)),
      startBadge: this.model.viewedBadge !== null ? badgeModelToBadge(this.model.viewedBadge) : null,
      shortName: this.model.selfShortName,
      showAction: false,
      canDonateInApp: true,
      onAction: () => {
      }
    })
  }

  @Builder
  expiredBadgeSheet() {
    ExpiredBadgeSheetContent({
      badge: this.model.expiredBadge !== null ? badgeModelToBadge(this.model.expiredBadge) : null,
      isLikelyASustainer: this.model.isLikelyASustainer,
      onDonate: () => {
        this.showExpiredBadgeSheet = false;
        this.model.dismissExpiredBadge();
        if (this.model.isLikelyASustainer) {
          // UNWIRED: app/.../AppSettingsActivity.kt boost intent — boost checkout not wired.
          this.pathStack.pushPathByName('AppSettingsNavigationPage', null);
        } else {
          this.pathStack.pushPathByName('AppSettingsNavigationPage', null);
        }
      },
      onNotNow: () => {
        this.showExpiredBadgeSheet = false;
        this.model.dismissExpiredBadge();
      }
    })
  }

  private snackbarMessage(): ResourceStr | null {
    if (this.model.snackbar === BadgesOverviewSnackbar.FAILED_TO_UPDATE_PROFILE) {
      return $r('app.string.BadgesOverviewFragment__failed_to_update_profile');
    }
    return null;
  }

  private gridBadges(): Badge[] {
    return this.model.badges.map((b) => badgeModelToBadge(b));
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
            Text($r('app.string.BadgesOverviewScreen__badges'))
              .fontSize(22)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.signal_colorOnSurface'))
              .margin({ left: 16 })
              .layoutWeight(1)
          }
          .width('100%')
          .height(64)
          .padding({ left: 16, right: 16 })
          .justifyContent(FlexAlign.Start)
          .alignItems(VerticalAlign.Center)
          .alignSelf(ItemAlign.Start)

          Scroll() {
            Column() {
              Text($r('app.string.BadgesOverviewFragment__my_badges'))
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

              BadgeGrid({
                badges: this.gridBadges(),
                selectedBadge: null,
                fadedBadgeId: this.model.fadedBadgeId,
                onBadgeClick: (badge: Badge) => {
                  this.model.onBadgeClickedById(badge.id);
                  if (this.model.expiredBadge !== null) {
                    this.showExpiredBadgeSheet = true;
                  } else if (this.model.viewedBadge !== null) {
                    this.showViewBadgeSheet = true;
                  }
                },
                badgeImage: this.badgeImage64
              })

              Row() {
                Column() {
                  Text($r('app.string.BadgesOverviewFragment__display_badges_on_profile'))
                    .fontSize(16)
                    .fontColor($r('app.color.signal_colorOnSurface'))
                }
                .layoutWeight(1)
                .alignItems(HorizontalAlign.Start)

                if (this.model.stage === BadgesOverviewStage.UPDATING_BADGE_DISPLAY_STATE) {
                  LoadingProgress()
                    .width(20)
                    .height(20)
                } else {
                  Toggle({ type: ToggleType.Switch, isOn: this.model.displayBadgesOnProfile })
                    .enabled(this.model.canChangeSettings())
                    .onChange((on: boolean) => this.model.onDisplayBadgesToggled(on))
                }
              }
              .width('100%')
              .padding({
                left: $r('app.float.gutter'),
                right: $r('app.float.gutter'),
                top: 16,
                bottom: 16
              })
              .justifyContent(FlexAlign.Start)
              .alignItems(VerticalAlign.Center)
              .onClick(() => {
                if (this.model.canChangeSettings()) {
                  this.model.onDisplayBadgesToggled(!this.model.displayBadgesOnProfile);
                }
              })

              Row() {
                Text($r('app.string.BadgesOverviewScreen__featured_badge'))
                  .fontSize(16)
                  .fontColor($r('app.color.signal_colorOnSurface'))
                  .layoutWeight(1)
                if (this.model.featuredBadge !== null) {
                  Text(this.model.featuredBadge.name)
                    .fontSize(16)
                    .fontColor($r('app.color.signal_colorOnSurfaceVariant'))
                }
              }
              .width('100%')
              .justifyContent(FlexAlign.Start)
              .padding({
                left: $r('app.float.gutter'),
                right: $r('app.float.gutter'),
                top: 16,
                bottom: 16
              })
              .opacity(this.model.canChangeSettings() ? 1 : 0.38)
              .alignSelf(ItemAlign.Start)
              .onClick(() => {
                if (this.model.canChangeSettings()) {
                  this.pathStack.pushPathByName('SelectFeaturedBadgePage', null);
                }
              })
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
          }
          .width('100%')
          .layoutWeight(1)
          .align(Alignment.TopStart)
        }
        .width('100%')
        .height('100%')

        if (this.snackbarMessage() !== null) {
          Column() {
            Text(this.snackbarMessage() as ResourceStr)
              .fontSize(14)
              .fontColor($r('app.color.signal_colorOnPrimary'))
              .backgroundColor($r('app.color.signal_colorInverseSurface'))
              .padding({ left: 16, right: 16, top: 12, bottom: 12 })
              .borderRadius(4)
              .margin({ left: 16, right: 16, bottom: 24 })
              .onClick(() => this.model.dismissSnackbar())
          }
          .width('100%')
          .height('100%')
          .justifyContent(FlexAlign.End)
          .alignItems(HorizontalAlign.Start)
          .hitTestBehavior(HitTestMode.Transparent)
        }

        Column()
          .bindSheet($$this.showViewBadgeSheet, this.viewBadgeSheet, {
            showClose: false,
            dragBar: true,
            backgroundColor: $r('app.color.signal_colorSurface'),
            onDisappear: () => {
              this.showViewBadgeSheet = false;
              this.model.dismissViewedBadge();
            }
          })

        Column()
          .bindSheet($$this.showExpiredBadgeSheet, this.expiredBadgeSheet, {
            showClose: false,
            dragBar: true,
            backgroundColor: $r('app.color.signal_colorSurface1'),
            onDisappear: () => {
              this.showExpiredBadgeSheet = false;
              this.model.dismissExpiredBadge();
            }
          })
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