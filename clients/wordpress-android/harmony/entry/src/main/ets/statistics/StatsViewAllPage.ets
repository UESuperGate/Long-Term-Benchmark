import { MainTopAppBar } from '../pages/components/DebugSharedPreferenceFlagsPage/MainTopAppBar';
import { StatsViewAllPageViewModel, StatsViewAllRow } from './viewmodel/StatsViewAllPageViewModel';

@Builder
export function StatsViewAllPageBuilder() {
  StatsViewAllPage();
}

@ComponentV2
export struct StatsViewAllPage {
  @Local private vm: StatsViewAllPageViewModel = new StatsViewAllPageViewModel();
  private pathStack: NavPathStack = new NavPathStack();

  build() {
    NavDestination() {
      Column() {
        MainTopAppBar({ title: this.vm.title, onNavigationIconClick: () => this.pathStack.pop() })
        if (this.vm.state === 'loading') {
          LoadingProgress().width(40).height(40)
        } else if (this.vm.state === 'error') {
          Column({ space: 16 }) {
            Text($r('app.string.stats_error_api'))
            Button($r('app.string.retry')).onClick(() => void this.vm.retry())
          }.layoutWeight(1).justifyContent(FlexAlign.Center)
        } else {
          List() {
            ForEach(this.vm.rows, (row: StatsViewAllRow) => {
              ListItem() {
                Row() {
                  Text(row.label).layoutWeight(1)
                  Text(row.value)
                }.width('100%').padding(12)
              }
            }, (row: StatsViewAllRow, index: number) => `${index}:${row.label}:${row.value}`)
          }.layoutWeight(1)
        }
      }.width('100%').height('100%')
    }.hideTitleBar(true).onReady((context: NavDestinationContext) => {
      this.pathStack = context.pathStack;
      this.vm.initialize(context.pathInfo.param as Record<string, string> | undefined);
    })
  }
}