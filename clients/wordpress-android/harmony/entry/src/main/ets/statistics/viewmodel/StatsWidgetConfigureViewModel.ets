import { AccountSessionStore } from '../../persistence/AccountSessionStore';
import { LocalSiteEntry, siteListStore } from '../../persistence/SiteListStore';

@ObservedV2
export class StatsWidgetConfigureViewModel {
  @Trace sites: LocalSiteEntry[] = [];
  @Trace selectedSiteId: number = 0;
  @Trace widgetColor: string = 'light';
  @Trace canComplete: boolean = false;
  @Trace widgetType: string = 'today';

  async load(): Promise<void> {
    if (!AccountSessionStore.isSignedIn()) {
      this.sites = [];
      return;
    }
    this.sites = await siteListStore.listSites();
    if (this.sites.length > 0 && this.selectedSiteId === 0) {
      this.selectedSiteId = this.sites[0].siteId;
    }
    this.updateCanComplete();
  }

  selectSite(siteId: number): void {
    this.selectedSiteId = siteId;
    this.updateCanComplete();
  }

  selectColor(color: string): void {
    this.widgetColor = color;
  }

  private updateCanComplete(): void {
    this.canComplete = this.selectedSiteId > 0 && AccountSessionStore.isSignedIn();
  }

  /** Platform widget host must persist settings and report configure result. */
  async complete(): Promise<boolean> {
    this.updateCanComplete();
    return this.canComplete;
  }
}