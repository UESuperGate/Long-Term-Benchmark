import { SiteRecord } from '../../persistence/model/SiteRecord';
import { ActivityLogFormattableRange } from '../../persistence/model/ActivityLogRecord';
import {
  activityLogRepository,
  formatActivityDate,
  formatActivityTime,
  parseFormattableRanges,
  showJetpackActorIcon
} from '../repository/ActivityLogRepository';
import { common } from '@kit.AbilityKit';

export interface ActivityLogDetailData {
  activityId?: string
  rewindId?: string
  actorName?: string
  actorRole?: string
  actorMetadata?: string
  actorIconUrl?: string
  showJetpackIcon?: boolean
  summary?: string
  message?: string
  createdDate?: string
  createdTime?: string
  isButtonVisible?: boolean
  isRestoreHidden?: boolean
  isDashboardCardEntry?: boolean
  site?: SiteRecord | object
}

@ObservedV2
export class ActivityLogDetailPageViewModel {
  @Trace activityId: string = ''
  @Trace rewindId: string = ''
  @Trace actorName: string = ''
  @Trace actorRole: string = ''
  @Trace actorMetadata: string = ''
  @Trace actorIconUrl: string = ''
  @Trace showJetpackIcon: boolean = false
  @Trace summary: string = ''
  @Trace message: string = ''
  @Trace messageRanges: ActivityLogFormattableRange[] = []
  @Trace createdDate: string = ''
  @Trace createdTime: string = ''
  @Trace buttonsVisible: boolean = true
  @Trace restoreHidden: boolean = false
  @Trace hasItem: boolean = false
  site: SiteRecord | undefined = undefined
  private dashboardCardEntry: boolean = false

  async initialize(data: ActivityLogDetailData | undefined): Promise<void> {
    if (!data) {
      return;
    }
    this.activityId = data.activityId ?? '';
    this.buttonsVisible = data.isButtonVisible ?? true;
    this.restoreHidden = data.isRestoreHidden ?? false;
    this.dashboardCardEntry = data.isDashboardCardEntry ?? false;
  const siteObj = data.site as SiteRecord | undefined;
    if (siteObj && siteObj.localId !== undefined && siteObj.siteId !== undefined) {
      this.site = siteObj;
    }
    if (this.site && this.activityId.length > 0) {
      await this.loadFromStore();
      return;
    }
    this.applyInlineSnapshot(data);
  }

  private applyInlineSnapshot(data: ActivityLogDetailData): void {
    this.rewindId = data.rewindId ?? '';
    this.actorName = data.actorName ?? '';
    this.actorRole = data.actorRole ?? '';
    this.actorMetadata = data.actorMetadata ?? '';
    this.actorIconUrl = data.actorIconUrl ?? '';
    this.showJetpackIcon = data.showJetpackIcon ?? false;
    this.summary = data.summary ?? '';
    this.message = data.message ?? '';
    this.createdDate = data.createdDate ?? '';
    this.createdTime = data.createdTime ?? '';
    this.hasItem = this.summary.length > 0 || this.message.length > 0 || this.actorName.length > 0;
  }

  private async loadFromStore(): Promise<void> {
    if (!this.site) {
      return;
    }
    const record = await activityLogRepository.findById(this.site, this.activityId, this.dashboardCardEntry);
    if (!record) {
      this.hasItem = false;
      return;
    }
    this.rewindId = record.rewindId;
    this.actorName = record.displayName;
    this.actorRole = record.role;
    this.actorMetadata = record.name;
    this.actorIconUrl = record.avatarUrl;
    this.showJetpackIcon = showJetpackActorIcon(record.actorType);
    this.summary = record.summary;
    this.message = record.text;
    this.messageRanges = parseFormattableRanges(record.formattableJson);
    this.createdDate = formatActivityDate(record.publishedMs);
    this.createdTime = formatActivityTime(record.publishedMs);
    this.hasItem = true;
  }

  async openMessageRange(context: common.UIAbilityContext, range: ActivityLogFormattableRange): Promise<void> {
    if (range.url && range.url.length > 0) {
      await context.openLink(range.url);
    }
  }
}