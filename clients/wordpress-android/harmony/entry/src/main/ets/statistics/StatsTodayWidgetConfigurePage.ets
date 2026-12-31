import { MainTopAppBar } from '../pages/components/DebugSharedPreferenceFlagsPage/MainTopAppBar';
import { StatsWidgetConfigureViewModel } from './viewmodel/StatsWidgetConfigureViewModel';
import { SiteRecord } from '../persistence/model/SiteRecord';

@Builder
export function StatsTodayWidgetConfigurePageBuilder() {
  StatsTodayWidgetConfigurePage();
}

@ComponentV2
export struct StatsTodayWidgetConfigurePage {
  @Local private vm: StatsWidgetConfigureViewModel = new StatsWidgetConfigureViewModel();
  private pathStack: NavPathStack = new NavPathStack();

  aboutToAppear(): void {
    this.vm.widgetType = 'today';
    void this.vm.load();
  }

  build() {
    NavDestination() {
      Column() {
        MainTopAppBar({ title: $r('app.string.stats_widget_today_insights_name'), onNavigationIconClick: () => this.pathStack.pop() })
        List() {
          ForEach(this.vm.sites, (site: SiteRecord) => {
            ListItem() {
              Text(site.name).onClick(() => this.vm.selectSite(site.siteId))
            }
          }, (site: SiteRecord) => `${site.localId}:${site.siteId}`)
        }.layoutWeight(1)
        Button($r('app.string.stats_widget_add')).enabled(this.vm.canComplete)
          .onClick(() => void this.vm.complete())
      }.width('100%').height('100%')
    }.hideTitleBar(true).onReady((context: NavDestinationContext) => {
      this.pathStack = context.pathStack;
    })
  }
}