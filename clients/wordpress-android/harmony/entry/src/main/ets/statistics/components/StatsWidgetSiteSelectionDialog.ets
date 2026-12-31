import { SiteRecord } from '../../persistence/model/SiteRecord';
import { StatsWidgetConfigureViewModel } from '../viewmodel/StatsWidgetConfigureViewModel';

@ComponentV2
export struct StatsWidgetSiteSelectionDialog {
  @Param vm: StatsWidgetConfigureViewModel = new StatsWidgetConfigureViewModel();
  @Event onPick: (siteId: number) => void = () => {};

  build() {
    Column() {
      Text($r('app.string.stats_widget_select_your_site')).fontWeight(FontWeight.Bold).padding(16)
      ForEach(this.vm.sites, (site: SiteRecord) => {
        Text(site.name).width('100%').padding(12).onClick(() => this.onPick(site.siteId))
      }, (site: SiteRecord) => `${site.localId}:${site.siteId}`)
    }.width('100%')
  }
}