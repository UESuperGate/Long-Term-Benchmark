import { MainTopAppBar } from '../pages/components/DebugSharedPreferenceFlagsPage/MainTopAppBar';
import { InsightsManagementPageViewModel } from './viewmodel/InsightsManagementPageViewModel';

@Builder
export function InsightsManagementPageBuilder() {
  InsightsManagementPage();
}

@ComponentV2
export struct InsightsManagementPage {
  @Local private vm: InsightsManagementPageViewModel = new InsightsManagementPageViewModel();
  private pathStack: NavPathStack = new NavPathStack();

  aboutToAppear(): void {
    void this.vm.load();
  }

  build() {
    NavDestination() {
      Column() {
        MainTopAppBar({
          title: $r('app.string.stats_insights_management_title'),
          onNavigationIconClick: () => {
            void this.vm.save();
            this.pathStack.pop();
          }
        })
        List() {
          ForEach(this.vm.items, (item: string) => {
            ListItem() { Text(item).padding(16) }
          }, (item: string) => item)
        }.layoutWeight(1)
      }.width('100%').height('100%')
    }.hideTitleBar(true).onReady((context: NavDestinationContext) => {
      this.pathStack = context.pathStack;
    })
  }
}