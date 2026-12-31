import { MainTopAppBar } from '../pages/components/DebugSharedPreferenceFlagsPage/MainTopAppBar';
import { PostStatsDay, PostStatsRow, PostStatsParams, PostStatsDetailPageViewModel } from './viewmodel/PostStatsDetailPageViewModel';

@Builder
export function PostStatsDetailPageBuilder() { PostStatsDetailPage() }

@ComponentV2
export struct PostStatsDetailPage {
  @Local private vm: PostStatsDetailPageViewModel = new PostStatsDetailPageViewModel();
  private pathStack: NavPathStack = new NavPathStack();

  @Builder private metric(label: Resource, value: number) {
    Column() { Text(value.toLocaleString()).fontWeight(FontWeight.Bold); Text(label).fontSize(12) }
      .alignItems(HorizontalAlign.Start).margin({ right: 24 })
  }
  @Builder private section(title: Resource, rows: PostStatsRow[]) {
    if (rows.length > 0) {
      Column() {
        Text(title).fontSize(16).fontWeight(FontWeight.Bold).padding({ bottom: 8 })
        Row() { Text($r('app.string.stats_months_and_years_period_label')).layoutWeight(1); Text($r('app.string.stats_months_and_years_views_label')) }.width('100%')
        ForEach(rows, (item: PostStatsRow, index: number) => {
          if (index > 0) { Divider() }
          Row() {
            Text(item.label).layoutWeight(1)
            if (item.change) { Text(item.change).margin({ right: 12 }) }
            Text(item.value.toLocaleString()).fontWeight(FontWeight.Bold)
          }.width('100%').padding({ top: 10, bottom: 10 })
        }, (item: PostStatsRow, index: number) => `${index}:${item.label}:${item.value}:${item.change}`)
      }.width('100%').alignItems(HorizontalAlign.Start).padding({ bottom: 24 })
    }
  }
  build() {
    NavDestination() {
      Column() {
        MainTopAppBar({ title: $r('app.string.stats_post_detail_title'), onNavigationIconClick: () => this.pathStack.pop() })
        if (this.vm.state === 'loading') {
          Column({ space: 12 }) {
            ForEach([0, 1, 2, 3, 4, 5], () => {
              Row().width('100%').height(32).backgroundColor($r('app.color.colorPrimary')).opacity(0.12)
            })
          }.width('100%').padding(16)
        } else if (this.vm.state === 'error') {
          Column({ space: 16 }) {
            if (this.vm.data.errorMessage) { Text(this.vm.data.errorMessage).textAlign(TextAlign.Center) }
            else { Text($r('app.string.stats_error_api')).textAlign(TextAlign.Center) }
            Button($r('app.string.retry')).onClick(() => void this.vm.retry())
          }.width('100%').layoutWeight(1).padding(16).justifyContent(FlexAlign.Center)
        } else {
          Scroll() {
            Column() {
              Text(this.vm.data.title || this.vm.data.post_title || '').fontSize(22).fontWeight(FontWeight.Bold)
              if (this.vm.data.hasPost && this.vm.data.date) { Text(this.vm.data.date).fontSize(12).padding({ top: 4 }) }
              Row() {
                // BUILDER-STATIC: route-supplied mock data is assigned once during initialization.
                this.metric($r('app.string.stats_views'), this.vm.data.totalViews ?? 0)
                if (this.vm.data.hasPost) {
                  // BUILDER-STATIC: route-supplied mock data is assigned once during initialization.
                  this.metric($r('app.string.stats_likes'), this.vm.data.likes ?? 0)
                  // BUILDER-STATIC: route-supplied mock data is assigned once during initialization.
                  this.metric($r('app.string.stats_comments'), this.vm.data.comments ?? 0)
                }
              }.width('100%').padding({ top: 16, bottom: 24 })
              if (this.vm.selected >= 0 && this.vm.data.days) {
                Row() {
                  Text(this.vm.data.days[this.vm.selected].date).layoutWeight(1).fontWeight(FontWeight.Bold)
                  Button('‹').enabled(this.vm.selected > Math.max(0, this.vm.data.days.length - 14)).onClick(() => this.vm.shift(-1))
                  Button('›').enabled(this.vm.selected < this.vm.data.days.length - 1).onClick(() => this.vm.shift(1))
                }.width('100%')
                Row() {
                  Text(this.vm.data.days[this.vm.selected].views.toLocaleString()).fontSize(28).fontWeight(FontWeight.Bold)
                  Text($r('app.string.stats_views')).margin({ left: 8 })
                }.width('100%').padding({ top: 8, bottom: 8 })
                // TODO(data-layer): replace bars with shared StatsDayViewsChart and source-derived chart scaling.
                Row({ space: 2 }) {
                  ForEach(this.vm.data.days.slice(Math.max(0, this.vm.data.days.length - 14)), (day: PostStatsDay, index: number) => {
                    Column() { Blank().layoutWeight(1); Row().width('100%').height(Math.min(100, day.views)).backgroundColor($r('app.color.colorPrimary')).opacity(index === this.vm.selected - Math.max(0, (this.vm.data.days?.length ?? 0) - 14) ? 1 : 0.35) }
                      .layoutWeight(1).height(120)
                  }, (day: PostStatsDay, index: number) => `${index}:${day.date}:${day.views}:${this.vm.selected}`)
                }.width('100%').height(120).padding({ bottom: 24 })
              }
              // BUILDER-STATIC: route-supplied mock data is assigned once during initialization.
              this.section($r('app.string.stats_detail_recent_weeks'), this.vm.data.weeks ?? [])
              // BUILDER-STATIC: route-supplied mock data is assigned once during initialization.
              this.section($r('app.string.stats_detail_months_and_years'), this.vm.data.years ?? [])
              // BUILDER-STATIC: route-supplied mock data is assigned once during initialization.
              this.section($r('app.string.stats_detail_average_views_per_day'), this.vm.data.averages ?? [])
            }.width('100%').alignItems(HorizontalAlign.Start).padding(16)
          }.width('100%').layoutWeight(1).align(Alignment.TopStart)
        }
      }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
    }.hideTitleBar(true).onReady((context: NavDestinationContext) => {
      this.pathStack = context.pathStack;
      this.vm.initialize(context.pathInfo.param as PostStatsParams | undefined);
    })
  }
}
