import { MainTopAppBar } from '../pages/components/DebugSharedPreferenceFlagsPage/MainTopAppBar';
import { StatsWidgetConfigureViewModel } from './viewmodel/StatsWidgetConfigureViewModel';

@Builder
export function StatsAllTimeWidgetConfigurePageBuilder() {
  StatsAllTimeWidgetConfigurePage();
}

@ComponentV2
export struct StatsAllTimeWidgetConfigurePage {
  @Local private vm: StatsWidgetConfigureViewModel = new StatsWidgetConfigureViewModel();
  private pathStack: NavPathStack = new NavPathStack();

  aboutToAppear(): void {
    this.vm.widgetType = 'all_time';
    void this.vm.load();
  }

  build() {
    NavDestination() {
      Column() {
        MainTopAppBar({ title: $r('app.string.stats_widget_all_time_title'), onNavigationIconClick: () => this.pathStack.pop() })
        Button($r('app.string.stats_widget_add')).enabled(this.vm.canComplete)
          .onClick(() => void this.vm.complete())
      }.width('100%').height('100%')
    }.hideTitleBar(true).onReady((context: NavDestinationContext) => {
      this.pathStack = context.pathStack;
    })
  }
}