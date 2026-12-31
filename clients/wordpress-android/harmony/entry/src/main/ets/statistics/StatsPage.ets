import { MainTopAppBar } from '../pages/components/DebugSharedPreferenceFlagsPage/MainTopAppBar';
import { StatsPageViewModel } from './viewmodel/StatsPageViewModel';

@Builder
export function StatsPageBuilder() {
  StatsPage();
}

@ComponentV2
export struct StatsPage {
  @Local private vm: StatsPageViewModel = new StatsPageViewModel();
  private pathStack: NavPathStack = new NavPathStack();

  aboutToAppear(): void {
    void this.vm.start();
  }

  build() {
    NavDestination() {
      Column() {
        MainTopAppBar({ title: $r('app.string.stats'), onNavigationIconClick: () => this.pathStack.pop() })
        if (this.vm.state === 'loading') {
          Column() { LoadingProgress().width(40).height(40) }
            .width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
        } else if (this.vm.state === 'error') {
          Column({ space: 16 }) {
            Text(this.vm.errorMessage.length > 0 ? this.vm.errorMessage : $r('app.string.stats_error_api'))
            Button($r('app.string.retry')).onClick(() => void this.vm.reload())
          }.width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
        } else {
          Column({ space: 12 }) {
            Row() { Text($r('app.string.stats_views')).layoutWeight(1); Text(this.vm.views).fontWeight(FontWeight.Bold) }
            Row() { Text($r('app.string.stats_visitors')).layoutWeight(1); Text(this.vm.visitors).fontWeight(FontWeight.Bold) }
          }.width('100%').padding(16)
        }
      }.width('100%').height('100%')
    }.hideTitleBar(true).onReady((context: NavDestinationContext) => {
      this.pathStack = context.pathStack;
    })
  }
}