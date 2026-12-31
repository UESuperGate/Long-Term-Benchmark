import { EmptyRouteParams, MediaPickerFeaturedRouteParams } from '../navigation/CommonRouteParams';
import {
  PrepublishingHomeActionModel,
  PrepublishingHomeHeaderModel,
  PrepublishingHomeListRow,
  PrepublishingHomePageParams,
  PrepublishingHomeRowKind,
  PrepublishingFeaturedImageModel,
  PrepublishingNavScreen,
  PrepublishingSocialModel
} from './model/PrepublishingHomePage/PrepublishingHomeModels';
import { PrepublishingHomePageViewModel } from './viewmodel/PrepublishingHomePageViewModel';
import { PrepublishingHomeHeader } from './components/PrepublishingHomePage/PrepublishingHomeHeader';
import { PrepublishingHomeActionRow } from './components/PrepublishingHomePage/PrepublishingHomeActionRow';
import { PrepublishingFeaturedImageRow } from './components/PrepublishingHomePage/PrepublishingFeaturedImageRow';
import { PrepublishingHomeSocialRow } from './components/PrepublishingHomePage/PrepublishingHomeSocialRow';

@Builder
export function PrepublishingHomePageBuilder() {
  PrepublishingHomePage()
}

// PrepublishingHomeFragment.kt, post_prepublishing_home_fragment.xml
@ComponentV2
export struct PrepublishingHomePage {
  @Local private vm: PrepublishingHomePageViewModel = new PrepublishingHomePageViewModel();
  private pathStack: NavPathStack = new NavPathStack();

  private rowKey(row: PrepublishingHomeListRow): string {
    if (row.rowKind === PrepublishingHomeRowKind.FEATURED_IMAGE) {
      const featured = row as PrepublishingFeaturedImageModel;
      return `${row.rowId}-${featured.visualState}-${featured.mediaUri}`;
    }
    if (row.rowKind === PrepublishingHomeRowKind.SOCIAL) {
      const social = row as PrepublishingSocialModel;
      return `${row.rowId}-${social.cardKind}`;
    }
    if (row.rowKind === PrepublishingHomeRowKind.HOME_ACTION) {
      const action = row as PrepublishingHomeActionModel;
      return `${row.rowId}-${action.clickable}-${action.actionResult}`;
    }
    return row.rowId;
  }

  private observeViewModel(): void {
    this.vm.onNavigateScreen = (screen: PrepublishingNavScreen) => {
      // PrepublishingBottomSheetFragment.kt:197-246 fragment swap inside sheet
      const emptyParams: EmptyRouteParams = {};
      this.pathStack.pushPathByName(screen, emptyParams);
    };
    this.vm.onSubmitFooter = (publishPost: boolean) => {
      // PrepublishingBottomSheetFragment.kt:278 — host publishes or schedules
      this.pathStack.pop({ publishPost: publishPost });
    };
    this.vm.onLaunchFeaturedImagePicker = (postId: number) => {
      // PrepublishingHomeFragment.kt:142-143
      const pickerParams: MediaPickerFeaturedRouteParams = { postId: postId, featuredImageMode: true };
      this.pathStack.pushPathByName('MediaPickerPage', pickerParams);
    };
    this.vm.onSyncFeaturedImageToEditor = () => {
      // PrepublishingHomeFragment.kt:146-147 — editor hook sync; no pop
    };
    this.vm.onConnectSocialProfiles = () => {
      // PrepublishingHomeSocialNoConnectionsItem.kt:69 — sheet host opens PublicizeListPage
    };
    this.vm.onDismissSocialConnectPrompt = () => {
      // EditorJetpackSocialViewModel dismiss for PRE_PUBLISHING
    };
  }

  @Builder
  listRow(row: PrepublishingHomeListRow) {
    if (row.rowKind === PrepublishingHomeRowKind.HEADER) {
      PrepublishingHomeHeader({ header: row as PrepublishingHomeHeaderModel })
    } else if (row.rowKind === PrepublishingHomeRowKind.HOME_ACTION) {
      PrepublishingHomeActionRow({
        action: row as PrepublishingHomeActionModel,
        onTap: (screen: PrepublishingNavScreen) => this.vm.onHomeActionTap(screen)
      })
    } else if (row.rowKind === PrepublishingHomeRowKind.FEATURED_IMAGE) {
      PrepublishingFeaturedImageRow({
        featured: row as PrepublishingFeaturedImageModel,
        menuRetryMode: this.vm.featuredMenuRetryMode,
        menuVisible: this.vm.featuredMenuVisible,
        onCardClick: () => this.vm.onFeaturedImageCardTap(),
        onMenuReplace: () => this.vm.onFeaturedMenuReplace(),
        onMenuRetry: () => this.vm.onFeaturedMenuRetry(),
        onMenuRemove: () => this.vm.onFeaturedMenuRemove(),
        onMenuDismiss: () => this.vm.onFeaturedMenuDismiss()
      })
    } else if (row.rowKind === PrepublishingHomeRowKind.SOCIAL) {
      PrepublishingHomeSocialRow({
        social: row as PrepublishingSocialModel,
        onCardTap: () => this.vm.onSocialCardTap(),
        onConnectProfiles: () => this.vm.onConnectProfilesClick(),
        onNotNow: () => this.vm.onSocialNotNowClick()
      })
    }
  }

  @Builder
  primaryFooterButton() {
    Button({ type: ButtonType.Normal }) {
      Text(this.vm.footerButton.label)
        .fontSize(14)
        .fontWeight(FontWeight.Medium)
        .letterSpacing(1.25)
        .textCase(TextCase.UpperCase)
        .fontColor($r('app.color.white'))
    }
    .width('100%')
    .height(48)
    .backgroundColor($r('app.color.colorPrimary'))
    .borderRadius(4)
    .onClick(() => this.vm.onFooterButtonTap())
  }

  build() {
    NavDestination() {
      Column() {
        Scroll() {
          Column() {
            ForEach(this.vm.listRows, (row: PrepublishingHomeListRow) => {
              this.listRow(row)
            }, (row: PrepublishingHomeListRow) => this.rowKey(row))
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
        }
        .width('100%')
        .layoutWeight(1)
        .align(Alignment.TopStart)
        .scrollBar(BarState.Auto)

        Column() {
          this.primaryFooterButton()
        }
        .width('100%')
        .padding({
          top: $r('app.float.margin_extra_extra_medium_large'),
          bottom: $r('app.float.margin_extra_medium_large'),
          left: $r('app.float.margin_extra_large'),
          right: $r('app.float.margin_extra_large')
        })
      }
      .width('100%')
      .height('100%')
      .alignItems(HorizontalAlign.Start)
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.bottom_bar_notification_badge'))
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
      this.observeViewModel();
      this.vm.start(ctx.pathInfo.param as PrepublishingHomePageParams | undefined);
      this.vm.onAppear();
    })
    .onShown(() => {
      // PrepublishingHomeFragment.kt:66-72 onResume refresh
      this.vm.refreshFeaturedImage();
    })
  }
}