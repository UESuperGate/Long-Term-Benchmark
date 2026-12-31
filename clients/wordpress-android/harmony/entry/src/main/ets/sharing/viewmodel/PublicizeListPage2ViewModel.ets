import { isNetworkAvailable } from '../../connectivity/WpNetworkAvailability';
import { SelectedSiteStore } from '../../persistence/SelectedSiteStore';
import { SiteRepository } from '../../sites/repository/SiteRepository';
import { PublicizeApi } from '../data/PublicizeApi';
import { publicizeStore } from '../data/PublicizeStore';
import {
  GOOGLE_PLUS_SERVICE_ID,
  PublicizeConnectionModel,
  PublicizeListRowModel,
  PublicizeServiceModel,
  TWITTER_SERVICE_ID
} from '../model/PublicizeModels';
import { AppLog } from '../../support/logging/AppLog';
import { AppLogTag } from '../../support/logging/AppLogTag';

@ObservedV2
export class PublicizeListPage2ViewModel {
  @Trace rows: PublicizeListRowModel[] = [];
  @Trace state: string = 'loading';
  @Trace showManage: boolean = false;
  @Trace showTwitterNotice: boolean = false;
  @Trace twitterNoticeAvatarUrl: string = '';

  async refreshFromLocal(): Promise<void> {
    const site = SiteRepository.getSelectedSite();
    if (site === undefined) {
      this.state = 'error';
      return;
    }
    const userId = await SelectedSiteStore.getCurrentUserId();
    const services = publicizeStore.getServices();
    const connections = publicizeStore.getConnectionsForSite(site.siteId);
    const filtered = PublicizeListPage2ViewModel.filterServices(services, connections, site.siteId);
    this.rows = PublicizeListPage2ViewModel.buildRows(filtered, connections, userId);
    this.state = this.rows.length > 0 ? 'loaded' : (isNetworkAvailable() ? 'emptyOnline' : 'emptyOffline');
    this.showManage = site.isUsingWpComRestApi === false || site.hasStatsModule;
    this.showTwitterNotice = PublicizeListPage2ViewModel.computeTwitterNotice(services, connections, userId);
  }

  async syncRemote(): Promise<void> {
    const site = SiteRepository.getSelectedSite();
    if (site === undefined || site.siteId <= 0) {
      return;
    }
    try {
      const services = await PublicizeApi.fetchExternalServices(site.siteId);
      publicizeStore.setServices(services);
    } catch (e) {
      AppLog.e(AppLogTag.SUPPORT, String(e));
    }
    try {
      const connections = await PublicizeApi.fetchConnections(site.siteId);
      publicizeStore.setConnections(connections);
    } catch (e) {
      AppLog.e(AppLogTag.SUPPORT, String(e));
    }
    await this.refreshFromLocal();
  }

  private static filterServices(services: PublicizeServiceModel[], connections: PublicizeConnectionModel[],
    siteId: number): PublicizeServiceModel[] {
    const out: PublicizeServiceModel[] = [];
    let hasGooglePlus = false;
    for (let i = 0; i < connections.length; i++) {
      if (connections[i].siteId === siteId && connections[i].serviceId === GOOGLE_PLUS_SERVICE_ID) {
        hasGooglePlus = true;
      }
    }
    for (let i = 0; i < services.length; i++) {
      const s = services[i];
      if (s.status !== 'ok' && s.id !== TWITTER_SERVICE_ID) {
        continue;
      }
      if (s.id === GOOGLE_PLUS_SERVICE_ID && !hasGooglePlus) {
        continue;
      }
      out.push(s);
    }
    return out;
  }

  private static buildRows(services: PublicizeServiceModel[], connections: PublicizeConnectionModel[],
    userId: number): PublicizeListRowModel[] {
    const rows: PublicizeListRowModel[] = [];
    for (let i = 0; i < services.length; i++) {
      const service = services[i];
      let names: string[] = [];
      for (let c = 0; c < connections.length; c++) {
        const conn = connections[c];
        if (conn.serviceId === service.id && conn.userId === userId) {
          if (conn.externalName.length > 0) {
            names.push(conn.externalName);
          }
        }
      }
      const connected = names.length > 0;
      rows.push(new PublicizeListRowModel(service, names.join(', '), connected));
    }
    rows.sort((a, b) => {
      if (a.isConnected !== b.isConnected) {
        return a.isConnected ? -1 : 1;
      }
      return a.service.label.toLowerCase().localeCompare(b.service.label.toLowerCase());
    });
    return rows;
  }

  private static computeTwitterNotice(services: PublicizeServiceModel[], connections: PublicizeConnectionModel[],
    userId: number): boolean {
    let twitterUnsupported = false;
    for (let i = 0; i < services.length; i++) {
      if (services[i].id === TWITTER_SERVICE_ID && services[i].status !== 'ok') {
        twitterUnsupported = true;
      }
    }
    if (!twitterUnsupported) {
      return false;
    }
    for (let c = 0; c < connections.length; c++) {
      const conn = connections[c];
      if (conn.serviceId === TWITTER_SERVICE_ID && conn.userId === userId) {
        return true;
      }
    }
    return false;
  }
}