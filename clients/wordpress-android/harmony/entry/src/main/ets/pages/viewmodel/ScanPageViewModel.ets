import { SelectedSiteRepository } from '../../persistence/SelectedSiteRepository';
import { SiteRecord } from '../../persistence/model/SiteRecord';
import { scanRepository } from '../../activityHistory/data/ScanRepository';
import { ThreatRecord } from '../../persistence/model/ThreatRecord';

export interface ScanThreat {
  id: number;
  title: string;
  description: string;
  detected: string;
  fixable: boolean;
}

export interface ScanPageParams {
  siteId?: number;
  localSiteId?: number;
  state?: string;
  threats?: ScanThreat[];
  validCredentials?: boolean;
  progress?: number;
  requestFixThreatId?: number;
  requestScanMessageId?: number;
}

@ObservedV2
export class ScanPageViewModel {
  @Trace state: string = 'loading';
  @Trace threats: ScanThreat[] = [];
  @Trace validCredentials: boolean = false;
  @Trace progress: number = 0;
  @Trace siteId: number = 0;
  @Trace localSiteId: number = 0;
  @Trace errorTitle: string = '';
  @Trace errorSubtitle: string = '';
  @Trace showFixDialog: boolean = false;
  @Trace fixing: boolean = false;
  @Trace toastMessage: string = '';
  private site?: SiteRecord;
  private polling: boolean = false;

  async load(params: ScanPageParams | undefined): Promise<void> {
    if (params?.siteId !== undefined) {
      this.siteId = params.siteId;
    }
    if (params?.localSiteId !== undefined) {
      this.localSiteId = params.localSiteId;
    }
    this.site = await this.resolveSite(params);
    if (this.site === undefined) {
      this.state = 'error';
      this.errorTitle = 'scan_failed';
      return;
    }
    this.siteId = this.site.siteId;
    this.localSiteId = this.site.localId;
    const cached = await scanRepository.loadCachedScan(this.site.localId);
    if (cached.state !== undefined) {
      this.applyScan(cached.state.state, cached.state.progress, cached.state.hasValidCredentials, cached.threats);
    }
    if (params?.requestFixThreatId !== undefined && params.requestFixThreatId > 0) {
      void this.pollFixForThreat(params.requestFixThreatId);
      return;
    }
    await this.refreshScan(false);
  }

  async refreshScan(userStarted: boolean): Promise<void> {
    if (this.site === undefined || this.polling) {
      return;
    }
    this.polling = true;
    if (this.state !== 'scanning' && !userStarted) {
      this.state = 'loading';
    }
    const result = await scanRepository.pollWhileScanning(this.site, userStarted);
    this.polling = false;
    if (result.kind === 'offline') {
      if (this.threats.length === 0) {
        this.state = 'error';
        this.errorTitle = 'no_network';
      } else {
        this.toastMessage = 'no_network_short';
      }
      return;
    }
    if (result.kind === 'error' || result.payload === undefined) {
      if (this.threats.length === 0) {
        this.state = 'error';
        this.errorTitle = 'request_failed';
      } else {
        this.toastMessage = 'request_failed_short';
      }
      return;
    }
    this.applyScan(result.payload.state, result.payload.progress, result.payload.hasValidCredentials,
      result.payload.threats);
  }

  async startScan(): Promise<void> {
    if (this.site === undefined) {
      return;
    }
    this.state = 'scanning';
    this.progress = 0;
    const ok = await scanRepository.startScan(this.site);
    if (!ok) {
      this.state = 'error';
      this.errorTitle = 'scan_request_failed';
      return;
    }
    await this.refreshScan(true);
  }

  retry(): void {
    void this.refreshScan(false);
  }

  openFixDialog(): void {
    if (this.hasFixable()) {
      this.showFixDialog = true;
    }
  }

  dismissFixDialog(): void {
    this.showFixDialog = false;
  }

  async confirmFixAll(): Promise<void> {
    if (this.site === undefined) {
      return;
    }
    this.showFixDialog = false;
    this.fixing = true;
    const ids = this.threats.filter((t: ScanThreat) => t.fixable).map((t: ScanThreat) => t.id);
    const ok = await scanRepository.fixAllFixable(this.site, ids);
    this.fixing = false;
    if (!ok) {
      this.toastMessage = 'fix_failed';
      return;
    }
    this.toastMessage = 'fix_started';
    await this.refreshScan(false);
  }

  hasFixable(): boolean {
    return this.threats.some((item: ScanThreat) => item.fixable);
  }

  private applyScan(state: string, progress: number, validCreds: boolean, threatRecords: ThreatRecord[]): void {
    this.validCredentials = validCreds;
    this.progress = progress;
    this.threats = threatRecords
      .filter((t: ThreatRecord) => t.status.toLowerCase() === 'current' || t.status.toLowerCase() === 'fixed')
      .map((t: ThreatRecord) => ScanPageViewModel.toUiThreat(t));
    const normalized = state.toUpperCase();
    if (normalized === 'SCANNING') {
      this.state = 'scanning';
    } else if (normalized === 'PROVISIONING') {
      this.state = 'provisioning';
    } else if (normalized === 'IDLE') {
      this.state = this.threats.length === 0 ? 'idle_clean' : 'idle_threats';
    } else {
      this.state = 'idle_threats';
    }
  }

  private async resolveSite(params: ScanPageParams | undefined): Promise<SiteRecord | undefined> {
    if (params?.localSiteId !== undefined) {
      const byLocal = SelectedSiteRepository.getSiteByLocalId(params.localSiteId);
      if (byLocal !== undefined) {
        return byLocal;
      }
    }
    const selected = await SelectedSiteRepository.getSelectedSite();
    if (selected !== undefined) {
      return selected;
    }
    if (params?.siteId !== undefined) {
      return {
        localId: params.localSiteId ?? 0,
        siteId: params.siteId,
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

  private async pollFixForThreat(threatId: number): Promise<void> {
    await this.refreshScan(false);
    this.toastMessage = `fix_poll_${threatId}`;
  }

  private static toUiThreat(record: ThreatRecord): ScanThreat {
    return {
      id: record.threatId,
      title: record.signature.length > 0 ? record.signature : record.description,
      description: record.description,
      detected: record.firstDetected > 0 ? new Date(record.firstDetected).toLocaleDateString() : '',
      fixable: record.fixableFixer.length > 0
    };
  }
}