import { AccountSessionStore } from '../../persistence/AccountSessionStore';
import { siteListStore } from '../../persistence/SiteListStore';
import { resolveStatsSite } from '../data/StatsSiteContext';

@ObservedV2
export class StatsConnectJetpackPageViewModel {
  @Trace siteUrl: string = '';
  @Trace userName: string = '';
  @Trace canInstall: boolean = false;
  @Trace termsAccepted: boolean = false;

  async initialize(params?: Record<string, Object>): Promise<void> {
    const site = await resolveStatsSite();
    this.siteUrl = String(params?.['site_url'] ?? site?.siteUrl ?? '');
    this.userName = await AccountSessionStore.getAccountUserName();
    const sites = await siteListStore.listSites();
    this.canInstall = sites.length > 0 && this.siteUrl.length > 0 && this.userName.length > 0;
  }
}