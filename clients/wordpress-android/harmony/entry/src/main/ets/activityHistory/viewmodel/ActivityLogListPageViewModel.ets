import { SiteRecord } from '../../persistence/model/SiteRecord';
import { ActivityLogRecord } from '../../persistence/model/ActivityLogRecord';
import {
  activityLogRepository,
  formatActivityDate,
  ActivityFetchFilter
} from '../repository/ActivityLogRepository';
import { WpNetworkError } from '../../connectivity/model/WpNetworkTypes';

export interface ActivityLogEvent {
  id: string
  date: string
  title: string
  description: string
  actorMetadata: string
  icon: Resource
  rewindable: boolean
  restoreHidden: boolean
  rewindId: string
  showDateHeader: boolean
}

export interface ActivityLogType {
  id: string
  label: string
  count: number
  selected: boolean
}

export interface ActivityLogListParams {
  site?: SiteRecord
  rewindableOnly?: boolean
  isRestoreHidden?: boolean
}

function gridIconResource(gridicon: string): Resource {
  if (gridicon === 'warning') {
    return $r('app.media.ic_notice_white_24dp');
  }
  return $r('app.media.ic_notice_white_24dp');
}

@ObservedV2
export class ActivityLogListPageViewModel {
  @Trace events: ActivityLogEvent[] = []
  @Trace types: ActivityLogType[] = []
  @Trace status: string = 'fetching'
  @Trace filterStatus: string = 'loading'
  @Trace filterOpen: boolean = false
  @Trace selectedTypes: string[] = []
  @Trace draftTypes: string[] = []
  @Trace startDate: Date | null = null
  @Trace endDate: Date | null = null
  @Trace rewindableOnly: boolean = false
  @Trace restoreHidden: boolean = false
  @Trace showFilterBar: boolean = true
  @Trace hasMore: boolean = false
  private site: SiteRecord | undefined = undefined
  private offset: number = 0
  private loadingMore: boolean = false
  private fetchGeneration: number = 0

  async start(params: ActivityLogListParams | undefined): Promise<void> {
    this.rewindableOnly = params?.rewindableOnly ?? false;
    this.restoreHidden = params?.isRestoreHidden ?? false;
    this.site = params?.site;
    this.showFilterBar = !this.rewindableOnly;
    await this.reloadFromCache();
    await this.fetchFirstPage();
  }

  private mapRows(records: ActivityLogRecord[], priorDate: string | null): ActivityLogEvent[] {
    const rows: ActivityLogEvent[] = [];
    let lastDate = priorDate;
    for (const record of records) {
      const dateLabel = formatActivityDate(record.publishedMs);
      const showHeader = lastDate !== dateLabel;
      lastDate = dateLabel;
      rows.push({
        id: record.activityId,
        date: dateLabel,
        title: record.summary,
        description: record.text,
        actorMetadata: record.name,
        icon: gridIconResource(record.gridicon),
        rewindable: record.rewindable,
        restoreHidden: this.restoreHidden,
        rewindId: record.rewindId,
        showDateHeader: showHeader
      });
    }
    return rows;
  }

  private async reloadFromCache(): Promise<void> {
    if (!this.site) {
      this.events = [];
      this.status = 'empty';
      return;
    }
    const cached = await activityLogRepository.loadCached(this.site, this.rewindableOnly);
    if (cached.length === 0) {
      return;
    }
    this.events = this.mapRows(cached, null);
    this.status = 'ready';
  }

  private buildFilter(): ActivityFetchFilter {
    return {
      offset: this.offset,
      afterMs: this.startDate?.getTime() ?? null,
      beforeMs: this.endDate?.getTime() ?? null,
      groupKeys: [...this.selectedTypes],
      rewindableOnly: this.rewindableOnly
    };
  }

  async fetchFirstPage(): Promise<void> {
    if (!this.site) {
      this.status = 'empty';
      return;
    }
    const generation = ++this.fetchGeneration;
    this.offset = 0;
    this.status = 'fetching';
    try {
      const result = await activityLogRepository.fetchActivities(this.site, this.buildFilter());
      if (generation !== this.fetchGeneration) {
        return;
      }
      const cached = await activityLogRepository.loadCached(this.site, this.rewindableOnly);
      this.events = this.mapRows(cached, null);
      this.hasMore = result.hasMore;
      this.status = this.events.length === 0 ? 'empty' : 'ready';
    } catch (_e) {
      if (generation !== this.fetchGeneration) {
        return;
      }
      this.status = this.events.length === 0 ? 'error' : 'ready';
    }
  }

  async retry(): Promise<void> {
    await this.fetchFirstPage();
  }

  async refresh(): Promise<void> {
    await this.fetchFirstPage();
  }

  async loadMore(): Promise<void> {
    if (!this.site || !this.hasMore || this.loadingMore) {
      return;
    }
    this.loadingMore = true;
    this.status = 'loadingMore';
    this.offset += 100;
    const generation = this.fetchGeneration;
    try {
      const result = await activityLogRepository.fetchActivities(this.site, this.buildFilter());
      if (generation !== this.fetchGeneration) {
        return;
      }
      const lastDate = this.events.length > 0 ? this.events[this.events.length - 1].date : null;
      const cached = await activityLogRepository.loadCached(this.site, this.rewindableOnly);
      const newSlice = cached.slice(this.events.length);
      this.events = [...this.events, ...this.mapRows(newSlice, lastDate)];
      this.hasMore = result.hasMore;
      this.status = 'ready';
    } catch (_e) {
      this.status = 'ready';
    } finally {
      this.loadingMore = false;
    }
  }

  async openFilter(): Promise<void> {
    this.draftTypes = [...this.selectedTypes];
    this.filterOpen = true;
    await this.loadFilterTypes();
  }

  private async loadFilterTypes(): Promise<void> {
    if (!this.site) {
      return;
    }
    this.filterStatus = 'loading';
    try {
      const counts = await activityLogRepository.fetchActivityTypeCounts(
        this.site,
        this.startDate?.getTime() ?? null,
        this.endDate?.getTime() ?? null
      );
      const types: ActivityLogType[] = [];
      for (let i = 0; i < counts.length; i++) {
        const c = counts[i];
        const row: ActivityLogType = {
          id: c.key,
          label: c.name,
          count: c.count,
          selected: this.draftTypes.includes(c.key)
        };
        types.push(row);
      }
      this.types = types;
      this.filterStatus = this.types.length === 0 ? 'empty' : 'ready';
    } catch (_e) {
      this.filterStatus = 'error';
    }
  }

  retryFilter(): void {
    this.loadFilterTypes().then(() => {});
  }

  toggleType(id: string): void {
    this.draftTypes = this.draftTypes.includes(id) ? this.draftTypes.filter((x: string) => x !== id) : [...this.draftTypes, id]
    const updated: ActivityLogType[] = [];
    for (let i = 0; i < this.types.length; i++) {
      const t = this.types[i];
      const row: ActivityLogType = {
        id: t.id,
        label: t.label,
        count: t.count,
        selected: this.draftTypes.includes(t.id)
      };
      updated.push(row);
    }
    this.types = updated;
  }

  applyTypes(): void {
    this.selectedTypes = [...this.draftTypes];
    this.filterOpen = false;
    this.refresh().then(() => {});
  }

  clearTypes(): void {
    this.selectedTypes = [];
    this.refresh().then(() => {});
  }

  clearDates(): void {
    this.startDate = null;
    this.endDate = null;
    this.refresh().then(() => {});
  }

  hasFilter(): boolean {
    return this.selectedTypes.length > 0 || this.startDate !== null;
  }

  async onDisappear(): Promise<void> {
    if (this.hasFilter() && this.site) {
      await activityLogRepository.clearFilteredCache(this.site);
    }
  }
}