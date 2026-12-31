import { wpComRestClient } from '../../connectivity/WpComRestClient';
import { WpNetworkError } from '../../connectivity/model/WpNetworkTypes';
import { wordPressRdbStore } from '../../persistence/WordPressRdbStore';
import {
  ActivityLogFormattableRange,
  ActivityLogRecord,
  ActivityLogTypeCount
} from '../../persistence/model/ActivityLogRecord';
import { SiteRecord } from '../../persistence/model/SiteRecord';

const PAGE_SIZE: number = 100;
const DAY_MS: number = 86400000;
const ACTOR_JETPACK_PLUGIN: string = 'plugin__jetpack/jetpack';

export interface ActivityFetchFilter {
  offset?: number;
  afterMs?: number | null;
  beforeMs?: number | null;
  groupKeys?: string[];
  rewindableOnly?: boolean;
  hiddenGroups?: string[];
}

export interface ActivityFetchResult {
  records: ActivityLogRecord[];
  totalItems: number;
  hasMore: boolean;
}

export function formatActivityDate(publishedMs: number): string {
  const d = new Date(publishedMs);
  return d.toLocaleDateString(undefined, { year: 'numeric', month: 'short', day: 'numeric' });
}

export function formatActivityTime(publishedMs: number): string {
  const d = new Date(publishedMs);
  return d.toLocaleTimeString(undefined, { hour: '2-digit', minute: '2-digit' });
}

export function showJetpackActorIcon(actorType: string): boolean {
  return actorType === ACTOR_JETPACK_PLUGIN;
}

export function parseFormattableRanges(formattableJson: string): ActivityLogFormattableRange[] {
  if (formattableJson.length === 0) {
    return [];
  }
  try {
    const root = JSON.parse(formattableJson) as Record<string, Object>;
    const ranges = root['ranges'] as Array<Record<string, Object>> | undefined;
    if (!ranges) {
      return [];
    }
    const out: ActivityLogFormattableRange[] = [];
    for (const range of ranges) {
      const start = Number(range['start']);
      const end = Number(range['end']);
      const url = range['url'] as string | undefined;
      const type = range['type'] as string | undefined;
      if (!Number.isNaN(start) && !Number.isNaN(end)) {
        out.push({ start, end, url, type });
      }
    }
    return out;
  } catch (_e) {
    return [];
  }
}

function parsePublishedIso(iso: string): number {
  const parsed = Date.parse(iso);
  return Number.isNaN(parsed) ? 0 : parsed;
}

function mapApiActivity(site: SiteRecord, item: Record<string, Object>): ActivityLogRecord | undefined {
  const activityId = (item['activity_id'] as string) ?? '';
  const summary = (item['summary'] as string) ?? '';
  const content = item['content'] as Record<string, Object> | undefined;
  const text = (content?.['text'] as string) ?? '';
  const publishedIso = (item['published'] as string) ?? '';
  if (activityId.length === 0 || summary.length === 0 || text.length === 0 || publishedIso.length === 0) {
    return undefined;
  }
  const actor = item['actor'] as Record<string, Object> | undefined;
  const formattable = content?.['formattable'] as Record<string, Object> | undefined;
  let formattableJson: string = '';
  if (formattable) {
    try {
      formattableJson = JSON.stringify(formattable);
    } catch (_e) {
      formattableJson = '';
    }
  }
  return {
    localSiteId: site.localId,
    remoteSiteId: site.siteId,
    activityId,
    summary,
    text,
    formattableJson,
    name: (item['name'] as string) ?? '',
    type: (item['type'] as string) ?? '',
    gridicon: (item['gridicon'] as string) ?? '',
    status: (item['status'] as string) ?? '',
    rewindable: item['is_rewindable'] === true,
    rewindId: (item['rewind_id'] as string) ?? '',
    publishedMs: parsePublishedIso(publishedIso),
    discarded: item['discarded'] === true,
    displayName: (actor?.['name'] as string) ?? (actor?.['display_name'] as string) ?? '',
    actorType: (actor?.['type'] as string) ?? '',
    wpcomUserId: Number(actor?.['wpcom_user_id'] ?? 0),
    avatarUrl: (actor?.['avatar_url'] as string) ?? '',
    role: (actor?.['role'] as string) ?? ''
  };
}

function utcQueryFromLocalMs(ms: number): string {
  const shifted = ms - new Date().getTimezoneOffset() * 60000;
  return new Date(shifted).toISOString();
}

export class ActivityLogRepository {
  async loadCached(site: SiteRecord, rewindableOnly: boolean): Promise<ActivityLogRecord[]> {
    return await wordPressRdbStore.getActivityLogsForSite(site.localId, rewindableOnly);
  }

  async findById(site: SiteRecord, activityId: string, dashboardCardEntry: boolean): Promise<ActivityLogRecord | undefined> {
    const cached = await wordPressRdbStore.getActivityLogById(site.localId, activityId);
    if (cached) {
      return cached;
    }
    if (!dashboardCardEntry) {
      return undefined;
    }
    return await this.findInDashboardCard(site, activityId);
  }

  private async findInDashboardCard(site: SiteRecord, activityId: string): Promise<ActivityLogRecord | undefined> {
    const json = await wordPressRdbStore.getDashboardCardJson(site.localId, 'activity');
    if (!json) {
      return undefined;
    }
    try {
      const root = JSON.parse(json) as Record<string, Object>;
      const activities = root['activities'] as Array<Record<string, Object>> | undefined;
      if (!activities) {
        return undefined;
      }
      for (const act of activities) {
        const mapped = mapApiActivity(site, act);
        if (mapped && mapped.activityId === activityId) {
          return mapped;
        }
      }
    } catch (_e) {
      return undefined;
    }
    return undefined;
  }

  async fetchActivities(site: SiteRecord, filter: ActivityFetchFilter): Promise<ActivityFetchResult> {
    const offset = filter.offset ?? 0;
    const page = Math.floor(offset / PAGE_SIZE) + 1;
    const query: Record<string, string> = {
      'page': String(page),
      'number': String(PAGE_SIZE)
    };
    if (filter.afterMs !== undefined && filter.afterMs !== null) {
      query['after'] = utcQueryFromLocalMs(filter.afterMs);
    }
    if (filter.beforeMs !== undefined && filter.beforeMs !== null) {
      const endInclusive = filter.beforeMs + DAY_MS - 1000;
      query['before'] = utcQueryFromLocalMs(endInclusive);
    }
    const groups = filter.groupKeys ?? [];
    for (let i = 0; i < groups.length; i++) {
      query[`group[${i}]`] = groups[i];
    }
    if (!filter.rewindableOnly && filter.hiddenGroups) {
      for (let i = 0; i < filter.hiddenGroups.length; i++) {
        query[`not_group[${i}]`] = filter.hiddenGroups[i];
      }
    }
    const path = `sites/${site.siteId}/activity/`;
    const response = await wpComRestClient.getV2(path, query);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw new WpNetworkError(`activity fetch failed: ${response.statusCode}`, response.statusCode);
    }
    const body = JSON.parse(response.body) as Record<string, Object>;
    const current = body['current'] as Record<string, Object> | undefined;
    const ordered = (current?.['orderedItems'] as Array<Record<string, Object>>) ?? [];
    const totalItems = Number(body['totalItems'] ?? ordered.length);
    const mapped: ActivityLogRecord[] = [];
    for (const item of ordered) {
      const record = mapApiActivity(site, item);
      if (record) {
        if (!filter.rewindableOnly || record.rewindable) {
          mapped.push(record);
        }
      }
    }
    if (page === 1 && (filter.groupKeys?.length ?? 0) === 0 &&
      filter.afterMs === undefined && filter.beforeMs === undefined) {
      await wordPressRdbStore.clearActivityLogsForSite(site.localId);
    }
    if (mapped.length > 0) {
      await wordPressRdbStore.upsertActivityLogs(mapped);
    }
    const hasMore = offset + PAGE_SIZE < totalItems;
    return { records: mapped, totalItems, hasMore };
  }

  async fetchActivityTypeCounts(
    site: SiteRecord,
    afterMs: number | null,
    beforeMs: number | null
  ): Promise<ActivityLogTypeCount[]> {
    const query: Record<string, string> = {};
    if (afterMs !== null) {
      query['after'] = utcQueryFromLocalMs(afterMs);
    }
    if (beforeMs !== null) {
      query['before'] = utcQueryFromLocalMs(beforeMs + DAY_MS - 1000);
    }
    const path = `sites/${site.siteId}/activity/count/group/`;
    const response = await wpComRestClient.getV2(path, query);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw new WpNetworkError(`activity types failed: ${response.statusCode}`, response.statusCode);
    }
    const body = JSON.parse(response.body) as Record<string, Object>;
    const groups = (body['groups'] as Array<Record<string, Object>>) ?? [];
    const out: ActivityLogTypeCount[] = [];
    for (const group of groups) {
      const key = (group['key'] as string) ?? '';
      const name = (group['name'] as string) ?? key;
      const count = Number(group['count'] ?? 0);
      if (key.length > 0 && count > 0) {
        out.push({ key, name, count });
      }
    }
    return out;
  }

  async clearFilteredCache(site: SiteRecord): Promise<void> {
    await wordPressRdbStore.clearActivityLogsForSite(site.localId);
  }
}

export const activityLogRepository: ActivityLogRepository = new ActivityLogRepository();