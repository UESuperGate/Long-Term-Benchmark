import { GutenbergKitPushRouteParams } from '../navigation/CommonRouteParams';
import { switchMainTab } from '../pages/MainShell';
import {
  PendingDraftNotificationLaunchParams
} from './model/PendingDraftNotificationPage/PendingDraftNotificationTypes';
import { PendingDraftNotificationPageViewModel } from './viewmodel/PendingDraftNotificationPageViewModel';

@Builder
export function PendingDraftNotificationPageBuilder() {
  PendingDraftNotificationPage()
}

@ComponentV2
export struct PendingDraftNotificationPage {
  @Local private vm: PendingDraftNotificationPageViewModel = new PendingDraftNotificationPageViewModel();
  private pathStack: NavPathStack = new NavPathStack();

  private navigateAfterOpen(clearTask: boolean): void {
    if (this.vm.routeTarget === 'siteError') {
      return;
    }
    if (clearTask) {
      switchMainTab('MySitePage');
      this.pathStack.clear();
    }
    if (this.vm.routeTarget === 'posts') {
      this.pathStack.pushPathByName('PostsListPage', null);
    } else if (this.vm.routeTarget === 'pages') {
      this.pathStack.pushPathByName('PagesPage', null);
    } else if (this.vm.routeTarget === 'editor') {
      const editorParams: GutenbergKitPushRouteParams = {
        postId: this.vm.postId,
        isPage: this.vm.isPage,
        openedFromPush: true
      };
      this.pathStack.pushPathByName('GutenbergKitPage', editorParams);
    }
  }

  private async handleLaunch(params: PendingDraftNotificationLaunchParams): Promise<void> {
    this.vm.setUntitledLabel('(Untitled)');
    this.vm.loadLaunchParams(params);
    const openedFromPush: boolean = params.openedFromPush ?? true;
    const clearTask: boolean = params.clearTask ?? true;
    if (openedFromPush) {
      // TODO(data-layer): AnalyticsTracker NOTIFICATION_PENDING_DRAFTS_TAPPED
      await this.vm.handleNotificationOpen(this.vm.selectedSiteAvailable);
      this.navigateAfterOpen(clearTask);
    } else {
      this.vm.preparePreviewMessage();
      await this.vm.buildAndShowNotificationForPost(this.vm.postId > 0 ? this.vm.postId : 42);
    }
  }

  build() {
    NavDestination() {
      Column() {
        if (this.vm.routeTarget === 'siteError') {
          Text($r('app.string.site_cannot_be_loaded'))
            .fontSize(16)
            .padding(24)
        } else if (this.vm.previewMessage.length > 0) {
          Text($r('app.string.app_name'))
            .fontSize(18)
            .fontWeight(FontWeight.Medium)
            .margin({ bottom: 8 })
          Text(this.vm.previewMessage)
            .fontSize(14)
            .maxLines(6)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
      }
      .width('100%')
      .height('100%')
      .padding(16)
      .alignItems(HorizontalAlign.Start)
      .justifyContent(FlexAlign.Start)
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.white'))
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
      const raw = ctx.pathInfo.param as PendingDraftNotificationLaunchParams;
      const params: PendingDraftNotificationLaunchParams = raw ?? {};
      this.handleLaunch(params);
    })
  }
}