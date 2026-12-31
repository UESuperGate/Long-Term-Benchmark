import { MainTopAppBar } from '../pages/components/DebugSharedPreferenceFlagsPage/MainTopAppBar';
import { NewStatsPageViewModel } from './viewmodel/NewStatsPageViewModel';

@Builder
export function NewStatsPageBuilder() {
  NewStatsPage();
}

@ComponentV2
export struct NewStatsPage {
  @Local private vm: NewStatsPageViewModel = new NewStatsPageViewModel();
  private pathStack: NavPathStack = new NavPathStack();

  aboutToAppear(): void {
    void this.vm.start();
  }

  build() {
    NavDestination() {
      Column() {
        MainTopAppBar({ title: $r('app.string.stats'), onNavigationIconClick: () => this.pathStack.pop() })
        Tabs({ index: this.vm.tabIndex }) {
          TabContent() {
            if (this.vm.state === 'loading') {
              LoadingProgress().width(40).height(40)
            } else {
              Text(`Traffic: ${this.vm.trafficSummary}`)
            }
          }.tabBar($r('app.string.stats_traffic'))
          TabContent() {
            Text(`Subscribers: ${this.vm.subscribersSummary}`)
          }.tabBar($r('app.string.stats_subscribers'))
          TabContent() {
            Text($r('app.string.stats_insights'))
          }.tabBar($r('app.string.stats_insights'))
        }
        .layoutWeight(1)
        .onChange((idx: number) => this.vm.tabIndex = idx)
      }.width('100%').height('100%')
    }.hideTitleBar(true).onReady((context: NavDestinationContext) => {
      this.pathStack = context.pathStack;
    })
  }
}