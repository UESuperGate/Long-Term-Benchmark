import { EngagedPeopleContent, EngagedPerson, EngagedLikedItem } from '../notifications/components/NotificationsDetailPage/EngagedPeopleContent';
import { EngagedPeopleCoordinator, EngagedListScenario } from './coordinator/EngagedPeopleCoordinator';

interface EngagementRouteParams {
  list_scenario?: EngagedListScenario;
  header?: EngagedLikedItem;
  people?: EngagedPerson[];
}

interface ReaderPagerNavParams {
  blogId: number;
  postId: number;
}

interface ReaderBlogNavParams {
  blogId: number;
  blogUrl: string;
}

@Builder
export function EngagedPeopleListPageBuilder() { EngagedPeopleListPage() }

@ComponentV2
export struct EngagedPeopleListPage {
  private pathStack: NavPathStack = new NavPathStack();
  @Local private coordinator: EngagedPeopleCoordinator = new EngagedPeopleCoordinator();

  build() {
    NavDestination() {
      Column() {
        Row() {
          Button('‹').onClick(() => this.pathStack.pop())
          if (this.coordinator.likeCount === 1) {
            Text($r('app.string.like_title_singular')).layoutWeight(1)
          } else {
            Text($r('app.string.like_title_plural', this.coordinator.likeCount)).layoutWeight(1)
          }
        }.width('100%')
        EngagedPeopleContent({
          header: this.coordinator.header,
          people: this.coordinator.people,
          loading: this.coordinator.loading,
          showEmpty: this.coordinator.showEmpty,
          emptyTitle: '',
          hasMore: this.coordinator.hasMore,
          loadingMore: this.coordinator.loadingMore,
          onRetry: () => { this.coordinator.refresh(); },
          onLoadMore: () => { this.coordinator.loadMore(); },
          onHeader: (item: EngagedLikedItem) => {
            const pagerParams: ReaderPagerNavParams = {
              blogId: item.siteId,
              postId: item.commentPostId || item.itemId
            };
            this.pathStack.pushPathByName('ReaderPostPagerPage', pagerParams);
          },
          onSite: (siteId: number, siteUrl: string) => {
            const blogParams: ReaderBlogNavParams = { blogId: siteId, blogUrl: siteUrl };
            this.pathStack.pushPathByName('ReaderPostListPage', blogParams);
          }
        }).layoutWeight(1)
      }.width('100%').height('100%')
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.placeholder'))
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
      const params = ctx.pathInfo.param as EngagementRouteParams | undefined;
      const scenario = params?.list_scenario;
      this.coordinator.initialize(scenario, params?.header, params?.people);
      this.coordinator.refresh();
    })
  }
}