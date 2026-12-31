import { SelectedSiteRepository } from '../../persistence/SelectedSiteRepository';
import { SiteRecord } from '../../persistence/model/SiteRecord';
import { scanRepository } from '../../activityHistory/data/ScanRepository';
import { ThreatRecord } from '../../persistence/model/ThreatRecord';
import { scanPersistence } from '../../persistence/ScanPersistence';

export interface ThreatDetailData {
  id: number;
  siteId: number;
  localSiteId: number;
  status: string;
  firstDetected: string;
  fixedOn: string;
  title: string;
  subtitle: string;
  description: string;
  fileName: string;
  context: string;
  diff: string;
  fixType: string;
  fixTarget: string;
  hasValidCredentials: boolean;
  canFix: boolean;
  canIgnore: boolean;
}

export interface ThreatDetailsParams {
  siteId?: number;
  localSiteId?: number;
  threatId?: number;
  threat?: ThreatDetailData;
}

@ObservedV2
export class ThreatDetailsPageViewModel {
  @Trace threat: ThreatDetailData | undefined = undefined;
  @Trace busy: boolean = false;
  @Trace error: string = '';
  @Trace confirmAction: string = '';
  pendingNavigation: string = '';
  private site?: SiteRecord;

  async start(params: ThreatDetailsParams | undefined): Promise<void> {
    if (params?.threat !== undefined) {
      this.threat = params.threat;
      return;
    }
    const threatId = params?.threatId ?? 0;
    if (threatId <= 0) {
      return;
    }
    this.site = await this.resolveSite(params);
    const record = await scanRepository.getThreat(threatId);
    if (record === undefined || this.site === undefined) {
      return;
    }
    const scanState = await scanPersistence.getScanState(this.site.localId);
    this.threat = ThreatDetailsPageViewModel.mapRecord(record, this.site, scanState?.hasValidCredentials ?? false);
  }

  openFixConfirm(): void { this.confirmAction = 'fix'; }
  openIgnoreConfirm(): void { this.confirmAction = 'ignore'; }
  dismissConfirm(): void { this.confirmAction = ''; }

  async confirmPending(): Promise<void> {
    if (this.threat === undefined || this.site === undefined) {
      return;
    }
    const action = this.confirmAction;
    this.confirmAction = '';
    if (action === 'fix') {
      await this.runFix();
    } else if (action === 'ignore') {
      await this.runIgnore();
    }
  }

  private async runFix(): Promise<void> {
    if (this.threat === undefined || this.site === undefined) {
      return;
    }
    this.busy = true;
    this.error = '';
    const ok = await scanRepository.fixThreat(this.site, this.threat.id);
    this.busy = false;
    if (!ok) {
      this.error = 'fix_network_or_server';
      return;
    }
    this.pendingNavigation = `scan_fix_${this.threat.id}`;
  }

  private async runIgnore(): Promise<void> {
    if (this.threat === undefined || this.site === undefined) {
      return;
    }
    this.busy = true;
    this.error = '';
    const ok = await scanRepository.ignoreThreat(this.site, this.threat.id);
    this.busy = false;
    if (!ok) {
      this.error = 'ignore_network_or_server';
      return;
    }
    this.pendingNavigation = 'scan_ignored';
  }

  private async resolveSite(params: ThreatDetailsParams | undefined): Promise<SiteRecord | undefined> {
    const localId = params?.localSiteId ?? 0;
    if (localId > 0) {
      const site = SelectedSiteRepository.getSiteByLocalId(localId);
      if (site !== undefined) {
        return site;
      }
    }
    const selected = await SelectedSiteRepository.getSelectedSite();
    if (selected !== undefined) {
      return selected;
    }
    if (params?.siteId !== undefined && params.siteId > 0) {
      return {
        localId: localId,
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

  private static mapRecord(record: ThreatRecord, site: SiteRecord, validCreds: boolean): ThreatDetailData {
    const status = record.status.toLowerCase();
    return {
      id: record.threatId,
      siteId: site.siteId,
      localSiteId: site.localId,
      status,
      firstDetected: record.firstDetected > 0 ? new Date(record.firstDetected).toLocaleDateString() : '',
      fixedOn: record.fixedOn > 0 ? new Date(record.fixedOn).toLocaleDateString() : '',
      title: record.signature.length > 0 ? record.signature : record.description,
      subtitle: record.description,
      description: record.description,
      fileName: record.fileName,
      context: record.context,
      diff: record.diff,
      fixType: record.fixableFixer,
      fixTarget: record.fixableTarget,
      hasValidCredentials: validCreds,
      canFix: status === 'current' && record.fixableFixer.length > 0 && validCreds,
      canIgnore: status === 'current'
    };
  }
}