import { MainTopAppBar } from '../pages/components/DebugSharedPreferenceFlagsPage/MainTopAppBar';
import { StatsWidgetConfigureViewModel } from './viewmodel/StatsWidgetConfigureViewModel';

@Builder
export function StatsViewsWidgetConfigurePageBuilder() {
  StatsViewsWidgetConfigurePage();
}

@ComponentV2
export struct StatsViewsWidgetConfigurePage {
  @Local private vm: StatsWidgetConfigureViewModel = new StatsWidgetConfigureViewModel();
  private pathStack: NavPathStack = new NavPathStack();

  aboutToAppear(): void {
    this.vm.widgetType = 'views';
    void this.vm.load();
  }

  build() {
    NavDestination() {
      Column() {
        MainTopAppBar({ title: $r('app.string.stats_widget_weekly_views_name'), onNavigationIconClick: () => this.pathStack.pop() })
        Button($r('app.string.stats_widget_add')).enabled(this.vm.canComplete)
          .onClick(() => void this.vm.complete())
      }.width('100%').height('100%')
    }.hideTitleBar(true).onReady((context: NavDestinationContext) => {
      this.pathStack = context.pathStack;
    })
  }
}