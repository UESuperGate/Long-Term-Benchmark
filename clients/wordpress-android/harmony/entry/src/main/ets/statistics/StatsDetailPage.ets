import { MainTopAppBar } from '../pages/components/DebugSharedPreferenceFlagsPage/MainTopAppBar';
import { StatsDetailRouteParams, StatsDetailPageViewModel } from './viewmodel/StatsDetailPageViewModel';
import { PostStatsDay, PostStatsRow } from '../posts/viewmodel/PostStatsDetailPageViewModel';

@Builder
export function StatsDetailPageBuilder() {
  StatsDetailPage();
}

@ComponentV2
export struct StatsDetailPage {
  @Local private vm: StatsDetailPageViewModel = new StatsDetailPageViewModel();
  private pathStack: NavPathStack = new NavPathStack();

  build() {
    NavDestination() {
      Column() {
        MainTopAppBar({ title: $r('app.string.stats_post_detail_title'), onNavigationIconClick: () => this.pathStack.pop() })
        if (this.vm.postVm.state === 'loading') {
          Column({ space: 12 }) {
            ForEach([0, 1, 2, 3, 4, 5], () => {
              Row().width('100%').height(32).backgroundColor($r('app.color.colorPrimary')).opacity(0.12)
            })
          }.width('100%').padding(16)
        } else if (this.vm.postVm.state === 'error') {
          Column({ space: 16 }) {
            Text(this.vm.postVm.errorMessage.length > 0 ? this.vm.postVm.errorMessage : $r('app.string.stats_error_api'))
            Button($r('app.string.retry')).onClick(() => void this.vm.postVm.retry())
          }.width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
        } else {
          Scroll() {
            Column() {
              Text(this.vm.postVm.data.title || this.vm.shellTitle).fontSize(20).fontWeight(FontWeight.Bold)
              Text(this.vm.postVm.formatMetric(this.vm.postVm.data.totalViews ?? 0)).fontSize(28).margin({ top: 8 })
              if (this.vm.postVm.data.days && this.vm.postVm.data.days.length > 0) {
                ForEach(this.vm.postVm.data.days.slice(-7), (day: PostStatsDay, index: number) => {
                  Row() {
                    Text(day.date).layoutWeight(1)
                    Text(day.views.toLocaleString())
                  }.width('100%').padding({ top: 8, bottom: 8 })
                }, (day: PostStatsDay, index: number) => `${index}:${day.date}:${day.views}`)
              }
              if (this.vm.postVm.data.weeks) {
                ForEach(this.vm.postVm.data.weeks, (row: PostStatsRow, index: number) => {
                  Row() {
                    Text(row.label).layoutWeight(1)
                    Text(row.value.toLocaleString())
                  }.width('100%').padding({ top: 6, bottom: 6 })
                }, (row: PostStatsRow, index: number) => `${index}:${row.label}:${row.value}`)
              }
            }.width('100%').padding(16)
          }.layoutWeight(1)
        }
      }.width('100%').height('100%')
    }.hideTitleBar(true).onReady((context: NavDestinationContext) => {
      this.pathStack = context.pathStack;
      this.vm.initializeShell(context.pathInfo.param as StatsDetailRouteParams | undefined);
    })
  }
}