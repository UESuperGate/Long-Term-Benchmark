import { SiteReference } from '../model/BlogPreferencesPage/SiteReference';
import { SiteSettingsPageViewModel } from './SiteSettingsPageViewModel';
import { SiteRecord } from '../../persistence/model/SiteRecord';
import { isNetworkAvailable } from '../../connectivity/WpNetworkAvailability';
import { WpNetworkMonitor } from '../../connectivity/WpNetworkMonitor';

@ObservedV2
export class BlogPreferencesPageViewModel {
  @Trace title: string = '';
  @Trace offline: boolean = false;
  @Trace disconnectToast: boolean = false;
  @Trace blogRemoved: boolean = false;

  readonly settingsVm: SiteSettingsPageViewModel = new SiteSettingsPageViewModel();
  siteRef: SiteReference | undefined = undefined;
  private wasConnected: boolean = true;

  async initialize(site: SiteRecord | undefined): Promise<void> {
    if (site === undefined) {
      this.title = '';
      return;
    }
    this.siteRef = SiteReference.fromRecord(site);
    this.title = this.siteRef?.displayTitle() ?? '';
    this.offline = !isNetworkAvailable();
    this.wasConnected = !this.offline;
    await this.settingsVm.initialize(site);
    this.title = this.settingsVm.settings.title.length > 0 ?
      SiteReference.fromRecord(site)?.displayTitle() ?? this.title : this.title;
  }

  async onVisibility(): Promise<void> {
    const online = await WpNetworkMonitor.isNetworkAvailable();
    if (this.wasConnected && !online) {
      this.disconnectToast = true;
    }
    this.wasConnected = online;
    this.offline = !online;
  }

  onSiteUpdated(site: SiteRecord): void {
    this.siteRef = SiteReference.fromRecord(site);
    this.title = this.siteRef?.displayTitle() ?? '';
  }

  markBlogRemoved(): void {
    this.blogRemoved = true;
  }
}