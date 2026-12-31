import { SelectedSiteRepository } from '../../persistence/SelectedSiteRepository';
import { SiteRecord } from '../../persistence/model/SiteRecord';
import { scanRepository } from '../data/ScanRepository';
import { ThreatItemBuilder } from '../data/ThreatItemBuilder';

export interface ScanHistoryThreat {
  id: number;
  firstDetectedDate: string;
  header: string;
  subHeader: string;
  status: string;
}

export interface ScanHistoryParams {
  siteId?: number;
  localSiteId?: number;
  threats?: ScanHistoryThreat[];
  state?: string;
}

const RETRY_DELAY_MS: number = 300;

@ObservedV2
export class ScanHistoryPageViewModel {
  @Trace selectedTab: number = 0;
  @Trace state: string = 'loading';
  @Trace threats: ScanHistoryThreat[] = [];
  siteId: number = 0;
  localSiteId: number = 0;
  private started: boolean = false;
  private site?: SiteRecord;

  initialize(params: ScanHistoryParams): void {
    this.siteId = params.siteId ?? 0;
    this.localSiteId = params.localSiteId ?? 0;
    if (params.threats !== undefined && params.state !== undefined) {
      this.threats = params.threats;
      this.state = params.state;
      return;
    }
    if (!this.started) {
      this.started = true;
      void this.loadHistory();
    }
  }

  selectTab(index: number): void { this.selectedTab = index; }

  retry(): void {
    this.state = 'loading';
    setTimeout(() => { void this.loadHistory(); }, RETRY_DELAY_MS);
  }

  filtered(): ScanHistoryThreat[] {
    return this.threats.filter((item: ScanHistoryThreat) =>
      this.selectedTab === 0 ? item.status === 'fixed' || item.status === 'ignored' :
        item.status === (this.selectedTab === 1 ? 'fixed' : 'ignored'));
  }

  showDate(index: number, items: ScanHistoryThreat[]): boolean {
    if (index === 0) {
      return items.length > 0;
    }
    return items[index - 1].firstDetectedDate !== items[index].firstDetectedDate;
  }

  private async loadHistory(): Promise<void> {
    this.site = await this.resolveSite();
    if (this.site === undefined) {
      this.state = 'error';
      return;
    }
    this.siteId = this.site.siteId;
    this.localSiteId = this.site.localId;
    const result = await scanRepository.fetchScanHistory(this.site);
    if (result.kind === 'offline') {
      this.state = 'offline';
      return;
    }
    if (result.kind === 'error' || result.threats === undefined) {
      this.state = 'error';
      return;
    }
    const threats: ScanHistoryThreat[] = [];
    for (let i = 0; i < result.threats.length; i++) {
      const t = result.threats[i];
      const row = ThreatItemBuilder.buildHistoryRow(t);
      const item: ScanHistoryThreat = {
        id: row.id,
        firstDetectedDate: row.firstDetectedDate,
        header: row.header,
        subHeader: row.subHeader,
        status: row.status
      };
      threats.push(item);
    }
    this.threats = threats;
    this.state = this.threats.length === 0 ? 'empty' : 'content';
  }

  private async resolveSite(): Promise<SiteRecord | undefined> {
    if (this.localSiteId > 0) {
      const local = SelectedSiteRepository.getSiteByLocalId(this.localSiteId);
      if (local !== undefined) {
        return local;
      }
    }
    const selected = await SelectedSiteRepository.getSelectedSite();
    if (selected !== undefined) {
      return selected;
    }
    if (this.siteId > 0) {
      return {
        localId: this.localSiteId,
        siteId: this.siteId,
        name: '',
        url: '',
        iconUrl: '',
        isWpCom: true,
        isUsingWpComRestApi: true,
        wpApiRestUrl: '',
        apiRestUsername: '',
        apiRestPassword: ''
      };
    }
    return undefined;
  }
}