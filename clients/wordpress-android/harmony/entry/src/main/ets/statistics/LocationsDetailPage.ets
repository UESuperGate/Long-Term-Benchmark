import { MainTopAppBar } from '../pages/components/DebugSharedPreferenceFlagsPage/MainTopAppBar';
import { LocationRow, LocationsDetailPageViewModel, LocationsDetailParams } from './viewmodel/LocationsDetailPageViewModel';

@Builder
export function LocationsDetailPageBuilder() {
  LocationsDetailPage();
}

@ComponentV2
export struct LocationsDetailPage {
  @Local private vm: LocationsDetailPageViewModel = new LocationsDetailPageViewModel();
  private pathStack: NavPathStack = new NavPathStack();

  build() {
    NavDestination() {
      Column() {
        MainTopAppBar({ title: $r('app.string.stats_country_views_label'), onNavigationIconClick: () => this.pathStack.pop() })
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
          Scroll() {
            Column({ space: 8 }) {
              Text(this.vm.totalViewsText).fontSize(24).fontWeight(FontWeight.Bold)
              if (this.vm.dateLabel.length > 0) { Text(this.vm.dateLabel).fontSize(12) }
              ForEach(this.vm.rows, (row: LocationRow, index: number) => {
                Column({ space: 4 }) {
                  Row() {
                    Text((index + 1).toString()).width(28)
                    Text(row.name).layoutWeight(1)
                    Text(row.viewsText).fontWeight(FontWeight.Bold)
                  }.width('100%').padding({ top: 8, bottom: 8 })
                  Row().width(`${row.barPercent}%`).height(4).backgroundColor($r('app.color.colorPrimary')).opacity(0.35)
                }.width('100%')
              }, (row: LocationRow, index: number) => `${index}:${row.code}:${row.views}`)
            }.width('100%').padding(16)
          }.layoutWeight(1)
        }
      }.width('100%').height('100%')
    }.hideTitleBar(true).onReady((context: NavDestinationContext) => {
      this.pathStack = context.pathStack;
      this.vm.initialize(context.pathInfo.param as LocationsDetailParams | undefined);
    })
  }
}