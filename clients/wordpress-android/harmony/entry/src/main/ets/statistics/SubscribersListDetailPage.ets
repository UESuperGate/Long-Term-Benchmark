import { MainTopAppBar } from '../pages/components/DebugSharedPreferenceFlagsPage/MainTopAppBar';
import { SubscriberDetailItem, SubscribersDetailParams, SubscribersListDetailPageViewModel } from './viewmodel/SubscribersListDetailPageViewModel';

@Builder
export function SubscribersListDetailPageBuilder() { SubscribersListDetailPage() }

@ComponentV2
export struct SubscribersListDetailPage {
  @Local private vm: SubscribersListDetailPageViewModel = new SubscribersListDetailPageViewModel();
  private pathStack: NavPathStack = new NavPathStack();
  build() {
    NavDestination() {
      Column() {
        MainTopAppBar({ title: $r('app.string.stats_subscribers_list'), onNavigationIconClick: () => this.pathStack.pop() })
        if (this.vm.state === 'loading') {
          Column() { LoadingProgress().width(40).height(40) }
            .width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
        } else if (this.vm.state === 'error') {
          Column({ space: 16 }) {
            Text($r('app.string.stats_error_api')).textAlign(TextAlign.Center)
            Button($r('app.string.retry')).onClick(() => void this.vm.retry())
          }.width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
        } else {
          List({ space: 4 }) {
            ListItem() {
              Row() {
                Text($r('app.string.stats_most_viewed_top_n', this.vm.items.length)).layoutWeight(1).fontSize(12)
                Text($r('app.string.stats_subscribers_since_header')).fontSize(12)
              }.width('100%').padding({ top: 8, bottom: 8 })
            }
            ForEach(this.vm.items, (item: SubscriberDetailItem, index: number) => {
              ListItem() {
                Row() {
                  Text(item.displayName).layoutWeight(1).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                  Text(item.formattedDate).fontSize(12).margin({ left: 12 })
                }.width('100%').padding({ top: 8, bottom: 8 })
              }
            }, (item: SubscriberDetailItem, index: number) => `${index}:${item.displayName}:${item.formattedDate}`)
            if (this.vm.loadingMore) {
              ListItem() {
                Row() { LoadingProgress().width(24).height(24) }.width('100%').padding(16).justifyContent(FlexAlign.Center)
              }
            }
            ListItem() {
              Row().width('100%').height(16)
            }
          }.width('100%').layoutWeight(1).padding({ left: 16, right: 16 })
            .onScrollIndex((_start: number, end: number) => {
              if (this.vm.canLoadMore && !this.vm.loadingMore && end >= this.vm.items.length - 5) {
                void this.vm.loadMore();
              }
            })
        }
      }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
    }.hideTitleBar(true).onReady((context: NavDestinationContext) => {
      this.pathStack = context.pathStack;
      this.vm.initialize(context.pathInfo.param as SubscribersDetailParams | undefined);
    })
  }
}
