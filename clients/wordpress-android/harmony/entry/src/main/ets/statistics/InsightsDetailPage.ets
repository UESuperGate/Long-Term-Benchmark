import { MainTopAppBar } from '../pages/components/DebugSharedPreferenceFlagsPage/MainTopAppBar';
import { InsightDetailParams, InsightMetricRow, InsightsDetailPageViewModel } from './viewmodel/InsightsDetailPageViewModel';

@Builder
export function InsightsDetailPageBuilder() {
  InsightsDetailPage();
}

@ComponentV2
export struct InsightsDetailPage {
  @Local private vm: InsightsDetailPageViewModel = new InsightsDetailPageViewModel();
  private pathStack: NavPathStack = new NavPathStack();

  build() {
    NavDestination() {
      Column() {
        MainTopAppBar({ title: $r('app.string.stats_insights_views_and_visitors'), onNavigationIconClick: () => this.pathStack.pop() })
        if (this.vm.state === 'loading') {
          Column() { LoadingProgress().width(40).height(40) }
            .width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
        } else if (this.vm.state === 'error') {
          Column({ space: 16 }) {
            Text($r('app.string.stats_error_api')).textAlign(TextAlign.Center)
            Button($r('app.string.retry')).onClick(() => void this.vm.retry())
          }.width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
        } else if (this.vm.state === 'empty') {
          Column() { Text($r('app.string.stats_no_data_yet')).textAlign(TextAlign.Center) }
            .width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
        } else {
          Refresh({ refreshing: $$this.vm.refreshing, offset: 80, friction: 100 }) {
            Scroll() {
              Column({ space: 8 }) {
                ForEach(this.vm.rows, (row: InsightMetricRow) => {
                  Row() {
                    Text(row.label).layoutWeight(1)
                    Text(row.value).fontWeight(FontWeight.Bold)
                  }.width('100%').padding({ top: 10, bottom: 10 })
                }, (row: InsightMetricRow) => `${row.label}:${row.value}`)
              }.width('100%').padding(16)
            }
          }.onRefreshing(() => void this.vm.refresh()).layoutWeight(1)
        }
      }.width('100%').height('100%')
    }.hideTitleBar(true).onReady((context: NavDestinationContext) => {
      this.pathStack = context.pathStack;
      this.vm.initialize(context.pathInfo.param as InsightDetailParams | undefined);
    })
  }
}