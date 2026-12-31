import { MainTopAppBar } from '../pages/components/DebugSharedPreferenceFlagsPage/MainTopAppBar';
import { StatsWidgetConfigureViewModel } from './viewmodel/StatsWidgetConfigureViewModel';

@Builder
export function StatsMinifiedWidgetConfigurePageBuilder() {
  StatsMinifiedWidgetConfigurePage();
}

@ComponentV2
export struct StatsMinifiedWidgetConfigurePage {
  @Local private vm: StatsWidgetConfigureViewModel = new StatsWidgetConfigureViewModel();
  private pathStack: NavPathStack = new NavPathStack();

  aboutToAppear(): void {
    this.vm.widgetType = 'minified';
    void this.vm.load();
  }

  build() {
    NavDestination() {
      Column() {
        MainTopAppBar({ title: $r('app.string.stats_widget_minified_name'), onNavigationIconClick: () => this.pathStack.pop() })
        Text($r('app.string.stats_widget_select_type')).padding(16)
        Button($r('app.string.stats_widget_add')).enabled(this.vm.canComplete)
          .onClick(() => void this.vm.complete())
      }.width('100%').height('100%')
    }.hideTitleBar(true).onReady((context: NavDestinationContext) => {
      this.pathStack = context.pathStack;
    })
  }
}