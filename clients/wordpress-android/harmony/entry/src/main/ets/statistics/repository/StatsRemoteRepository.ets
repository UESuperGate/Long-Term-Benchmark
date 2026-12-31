import { wpComRestClient } from '../../connectivity/WpComRestClient';
import { isAuthHttp, isHttpSuccess, resolveStatsSite } from '../data/StatsSiteContext';

export type StatsLoadError = 'no_site' | 'no_token' | 'api' | 'auth' | 'unexpected';

export interface EmailSummaryRow {
  title: string;
  opens: number;
  clicks: number;
}

export interface TagsGroupTagRow {
  name: string;
  tagType: string;
  link: string;
}

export interface TagsGroupRow {
  name: string;
  views: number;
  link: string;
  tags: TagsGroupTagRow[];
}

export interface SubscriberListRow {
  displayName: string;
  subscribedSince: string;
}

export interface PostStatsDayRow {
  date: string;
  views: number;
}

export interface PostStatsPeriodRow {
  label: string;
  value: number;
  change?: string;
}

export interface PostStatsPayload {
  title: string;
  date: string;
  totalViews: number;
  likes: number;
  comments: number;
  hasPost: boolean;
  days: PostStatsDayRow[];
  weeks: PostStatsPeriodRow[];
  years: PostStatsPeriodRow[];
  averages: PostStatsPeriodRow[];
}

export interface YearInReviewRow {
  year: string;
  totalPosts: number;
  totalComments: number;
  avgComments: number;
  totalLikes: number;
  avgLikes: number;
  totalWords: number;
  avgWords: number;
}

export interface UtmPostRow {
  title: string;
  views: number;
}

export interface UtmDetailRow {
  name: string;
  views: number;
  posts: UtmPostRow[];
}

export interface UtmDetailPayload {
  totalViews: number;
  dateRange: string;
  items: UtmDetailRow[];
}

export interface TopPostRow {
  id: number;
  title: string;
  views: number;
  href: string;
  type: string;
}

export interface LocationCountryRow {
  code: string;
  name: string;
  views: number;
}

export interface EmailsSummaryResult {
  ok: boolean;
  items: EmailSummaryRow[];
  error: StatsLoadError | undefined;
}

export interface TagsSummaryResult {
  ok: boolean;
  groups: TagsGroupRow[];
  error: StatsLoadError | undefined;
}

export interface SubscribersPageResult {
  ok: boolean;
  items: SubscriberListRow[];
  error: StatsLoadError | undefined;
}

export interface PostStatsResult {
  ok: boolean;
  data: PostStatsPayload | undefined;
  error: StatsLoadError | undefined;
}

export interface YearInReviewResult {
  ok: boolean;
  rows: YearInReviewRow[];
  error: StatsLoadError | undefined;
}

export interface UtmDetailResult {
  ok: boolean;
  payload: UtmDetailPayload | undefined;
  error: StatsLoadError | undefined;
}

export interface TopPostsResult {
  ok: boolean;
  rows: TopPostRow[];
  totalViews: number;
  dateLabel: string;
  error: StatsLoadError | undefined;
}

export interface CountryViewsResult {
  ok: boolean;
  countries: LocationCountryRow[];
  totalViews: number;
  error: StatsLoadError | undefined;
}

interface EmailSummaryQuery {
  period: string;
  quantity: string;
  sort_field: string;
  sort_order: string;
}

interface TagsMaxQuery {
  max: string;
}

interface SubscribersQuery {
  user_type: string;
  per_page: string;
  page: string;
  sort: string;
  sort_order: string;
}

interface UtmStatsQuery {
  max: string;
  date: string;
  days: string;
  query_top_posts: string;
}

interface TopPostsQuery {
  period: string;
  max: string;
  date: string;
}

interface CountryViewsQuery {
  period: string;
  max: string;
  date: string;
}

function stringQuery(): Record<string, string> {
  return {} as Record<string, string>;
}

const EMAILS_MAX: number = 25;
const TAGS_DETAIL_MAX: number = 100;
const SUBSCRIBERS_PAGE_SIZE: number = 20;

const insightsYearsCache: Map<number, YearInReviewRow[]> = new Map();
const tagsCache: Map<string, TagsGroupRow[]> = new Map();
const inflightTags: Map<string, Promise<TagsGroupRow[] | StatsLoadError>> = new Map();

function parseError(statusCode: number): StatsLoadError {
  if (isAuthHttp(statusCode)) {
    return 'auth';
  }
  return 'api';
}

export class StatsRemoteRepository {
  async fetchEmailsSummary(quantity: number = EMAILS_MAX): Promise<EmailsSummaryResult> {
    const site = await resolveStatsSite();
    if (site === undefined) {
      return { ok: false, items: [], error: 'no_site' };
    }
    try {
      const emailQuery = stringQuery();
      emailQuery.period = 'all_time';
      emailQuery.quantity = String(quantity);
      emailQuery.sort_field = 'post_date';
      emailQuery.sort_order = 'desc';
      const response = await wpComRestClient.getV11(`sites/${site.siteId}/stats/emails/summary/`, emailQuery);
      if (!isHttpSuccess(response.statusCode)) {
        return { ok: false, items: [], error: parseError(response.statusCode) };
      }
      const json = JSON.parse(response.body) as Record<string, Object>;
      const postsRaw = json['posts'] as Object[] | undefined;
      const items: EmailSummaryRow[] = [];
      if (postsRaw !== undefined) {
        for (let i = 0; i < postsRaw.length; i++) {
          const row = postsRaw[i] as Record<string, Object>;
          const summary: EmailSummaryRow = {
            title: String(row['title'] ?? ''),
            opens: Number(row['opens'] ?? 0),
            clicks: Number(row['clicks'] ?? 0)
          };
          items.push(summary);
        }
      }
      return { ok: true, items, error: undefined };
    } catch (_e) {
      return { ok: false, items: [], error: 'unexpected' };
    }
  }

  async fetchTags(max: number = TAGS_DETAIL_MAX, forceRefresh: boolean = false): Promise<TagsSummaryResult> {
    const site = await resolveStatsSite();
    if (site === undefined) {
      return { ok: false, groups: [], error: 'no_site' };
    }
    const cacheKey = `${site.siteId}_${max}`;
    if (!forceRefresh) {
      const cached = tagsCache.get(cacheKey);
      if (cached !== undefined) {
        return { ok: true, groups: cached, error: undefined };
      }
      const pending = inflightTags.get(cacheKey);
      if (pending !== undefined) {
        const result = await pending;
        if (typeof result === 'string') {
          return { ok: false, groups: [], error: result };
        }
        return { ok: true, groups: result, error: undefined };
      }
    }
    const fetchPromise = this.loadTags(site.siteId, max);
    inflightTags.set(cacheKey, fetchPromise);
    const groups = await fetchPromise;
    inflightTags.delete(cacheKey);
    if (typeof groups === 'string') {
      return { ok: false, groups: [], error: groups };
    }
    tagsCache.set(cacheKey, groups);
    return { ok: true, groups, error: undefined };
  }

  private async loadTags(siteId: number, max: number): Promise<TagsGroupRow[] | StatsLoadError> {
    try {
      const tagsQuery = stringQuery();
      tagsQuery.max = String(max);
      const response = await wpComRestClient.getV11(`sites/${siteId}/stats/tags`, tagsQuery);
      if (!isHttpSuccess(response.statusCode)) {
        return parseError(response.statusCode);
      }
      const json = JSON.parse(response.body) as Record<string, Object>;
      const groupsRaw = json['tags'] as Object[] | undefined;
      const groups: TagsGroupRow[] = [];
      if (groupsRaw !== undefined) {
        for (let i = 0; i < groupsRaw.length; i++) {
          const g = groupsRaw[i] as Record<string, Object>;
          const tagsRaw = g['tags'] as Object[] | undefined;
          const tagItems: TagsGroupTagRow[] = [];
          const names: string[] = [];
          let link = '';
          if (tagsRaw !== undefined) {
            for (let t = 0; t < tagsRaw.length; t++) {
              const tag = tagsRaw[t] as Record<string, Object>;
              const name = String(tag['name'] ?? '');
              const type = String(tag['type'] ?? '');
              const tagLink = String(tag['link'] ?? '');
              names.push(name);
              const tagItem: TagsGroupTagRow = { name: name, tagType: type, link: tagLink };
              tagItems.push(tagItem);
              if (link.length === 0 && tagLink.length > 0) {
                link = tagLink;
              }
            }
          }
          const group: TagsGroupRow = {
            name: names.join(' / '),
            views: Number(g['views'] ?? 0),
            link: tagItems.length === 1 ? tagItems[0].link : link,
            tags: tagItems
          };
          groups.push(group);
        }
      }
      return groups;
    } catch (_e) {
      return 'unexpected';
    }
  }

  async fetchSubscribersPage(page: number, perPage: number = SUBSCRIBERS_PAGE_SIZE): Promise<SubscribersPageResult> {
    const site = await resolveStatsSite();
    if (site === undefined) {
      return { ok: false, items: [], error: 'no_site' };
    }
    try {
      const subscribersQuery = stringQuery();
      subscribersQuery.user_type = 'wpcom';
      subscribersQuery.per_page = String(perPage);
      subscribersQuery.page = String(page);
      subscribersQuery.sort = 'date_subscribed';
      subscribersQuery.sort_order = 'desc';
      const response = await wpComRestClient.getV2(`sites/${site.siteId}/subscribers_by_user_type`, subscribersQuery);
      if (!isHttpSuccess(response.statusCode)) {
        return { ok: false, items: [], error: parseError(response.statusCode) };
      }
      const json = JSON.parse(response.body) as Record<string, Object>;
      const subs = json['subscribers'] as Object[] | undefined;
      const items: SubscriberListRow[] = [];
      if (subs !== undefined) {
        for (let i = 0; i < subs.length; i++) {
          const row = subs[i] as Record<string, Object>;
          const rawDate = String(row['date_subscribed'] ?? '');
          const sub: SubscriberListRow = {
            displayName: String(row['display_name'] ?? ''),
            subscribedSince: rawDate
          };
          items.push(sub);
        }
      }
      return { ok: true, items, error: undefined };
    } catch (_e) {
      return { ok: false, items: [], error: 'unexpected' };
    }
  }

  async fetchPostStats(postId: number): Promise<PostStatsResult> {
    if (postId < 0) {
      return { ok: false, data: undefined, error: 'unexpected' };
    }
    const site = await resolveStatsSite();
    if (site === undefined) {
      return { ok: false, data: undefined, error: 'no_site' };
    }
    try {
      const response = await wpComRestClient.getV11(`sites/${site.siteId}/stats/post/${postId}`);
      if (!isHttpSuccess(response.statusCode)) {
        return { ok: false, data: undefined, error: parseError(response.statusCode) };
      }
      const json = JSON.parse(response.body) as Record<string, Object>;
      const postObj = json['post'] as Record<string, Object> | undefined;
      const hasPost = postObj !== undefined;
      const dailyRaw = json['daily_views'] as Object[] | undefined;
      const days: PostStatsDayRow[] = [];
      if (dailyRaw !== undefined) {
        for (let i = 0; i < dailyRaw.length; i++) {
          const d = dailyRaw[i] as Record<string, Object>;
          const dayRow: PostStatsDayRow = {
            date: String(d['period'] ?? ''),
            views: Number(d['views'] ?? 0)
          };
          days.push(dayRow);
        }
      }
      const weeks: PostStatsPeriodRow[] = [];
      const weeksRaw = json['weeks'] as Object[] | undefined;
      if (weeksRaw !== undefined) {
        for (let w = weeksRaw.length - 1; w >= 0; w--) {
          const week = weeksRaw[w] as Record<string, Object>;
          const dayList = week['days'] as Object[] | undefined;
          let start = '';
          let end = '';
          if (dayList !== undefined && dayList.length > 0) {
            start = String((dayList[0] as Record<string, Object>)['day'] ?? '');
            end = String((dayList[dayList.length - 1] as Record<string, Object>)['day'] ?? '');
          }
          const weekRow: PostStatsPeriodRow = {
            label: start.length > 0 && end.length > 0 ? `${start} – ${end}` : String(week['week'] ?? ''),
            value: Number(week['total'] ?? 0)
          };
          weeks.push(weekRow);
        }
      }
      const years: PostStatsPeriodRow[] = [];
      const yearsObj = json['years'] as Record<string, Object> | undefined;
      if (yearsObj !== undefined) {
        const keys = Object.keys(yearsObj).sort((a, b) => Number(b) - Number(a));
        for (let i = 0; i < keys.length; i++) {
          const y = yearsObj[keys[i]] as Record<string, Object>;
          const yearRow: PostStatsPeriodRow = { label: keys[i], value: Number(y['total'] ?? 0) };
          years.push(yearRow);
        }
      }
      const averages: PostStatsPeriodRow[] = [];
      const avgObj = json['averages'] as Record<string, Object> | undefined;
      if (avgObj !== undefined) {
        const keys = Object.keys(avgObj).sort((a, b) => Number(b) - Number(a));
        for (let i = 0; i < keys.length; i++) {
          const y = avgObj[keys[i]] as Record<string, Object>;
          const avgRow: PostStatsPeriodRow = { label: keys[i], value: Number(y['overall'] ?? 0) };
          averages.push(avgRow);
        }
      }
      const data: PostStatsPayload = {
        title: hasPost ? String(postObj!['title'] ?? '') : '',
        date: hasPost ? String(postObj!['date'] ?? '') : '',
        totalViews: Number(json['views'] ?? 0),
        likes: Number(json['like_count'] ?? 0),
        comments: Number((json['discussion'] as Record<string, Object> | undefined)?.['comment_count'] ?? 0),
        hasPost,
        days,
        weeks,
        years,
        averages
      };
      return { ok: true, data, error: undefined };
    } catch (_e) {
      return { ok: false, data: undefined, error: 'unexpected' };
    }
  }

  async fetchYearInReview(forceRefresh: boolean = false): Promise<YearInReviewResult> {
    const site = await resolveStatsSite();
    if (site === undefined) {
      return { ok: false, rows: [], error: 'no_site' };
    }
    if (!forceRefresh) {
      const cached = insightsYearsCache.get(site.siteId);
      if (cached !== undefined) {
        return { ok: true, rows: cached, error: undefined };
      }
    }
    try {
      const response = await wpComRestClient.getV11(`sites/${site.siteId}/stats/insights`);
      if (!isHttpSuccess(response.statusCode)) {
        return { ok: false, rows: [], error: parseError(response.statusCode) };
      }
      const json = JSON.parse(response.body) as Record<string, Object>;
      const yearsRaw = json['years'] as Object[] | undefined;
      const rows: YearInReviewRow[] = [];
      if (yearsRaw !== undefined) {
        for (let i = 0; i < yearsRaw.length; i++) {
          const y = yearsRaw[i] as Record<string, Object>;
          const year: YearInReviewRow = {
            year: String(y['year'] ?? ''),
            totalPosts: Number(y['total_posts'] ?? 0),
            totalComments: Number(y['total_comments'] ?? 0),
            avgComments: Number(y['average_comments'] ?? 0),
            totalLikes: Number(y['total_likes'] ?? 0),
            avgLikes: Number(y['average_likes'] ?? 0),
            totalWords: Number(y['total_words'] ?? 0),
            avgWords: Number(y['average_words'] ?? 0)
          };
          rows.push(year);
        }
      }
      const currentYear = String(new Date().getFullYear());
      if (!rows.some((r) => r.year === currentYear)) {
        const current: YearInReviewRow = {
          year: currentYear,
          totalPosts: 0,
          totalComments: 0,
          avgComments: 0,
          totalLikes: 0,
          avgLikes: 0,
          totalWords: 0,
          avgWords: 0
        };
        rows.push(current);
      }
      rows.sort((a, b) => Number(b.year) - Number(a.year));
      insightsYearsCache.set(site.siteId, rows);
      return { ok: true, rows, error: undefined };
    } catch (_e) {
      return { ok: false, rows: [], error: 'unexpected' };
    }
  }

  async fetchUtm(keysPath: string, date: string, days: number): Promise<UtmDetailResult> {
    const site = await resolveStatsSite();
    if (site === undefined) {
      return { ok: false, payload: undefined, error: 'no_site' };
    }
    try {
      const utmQuery = stringQuery();
      utmQuery.max = '0';
      utmQuery.date = date;
      utmQuery.days = String(days);
      utmQuery.query_top_posts = '1';
      const response = await wpComRestClient.getV11(`sites/${site.siteId}/stats/utm/${keysPath}`, utmQuery);
      if (!isHttpSuccess(response.statusCode)) {
        return { ok: false, payload: undefined, error: parseError(response.statusCode) };
      }
      const json = JSON.parse(response.body) as Record<string, Object>;
      const topValues = json['top_utm_values'] as Object[] | undefined;
      const items: UtmDetailRow[] = [];
      let totalViews = 0;
      if (topValues !== undefined) {
        for (let i = 0; i < topValues.length; i++) {
          const row = topValues[i] as Record<string, Object>;
          const views = Number(row['views'] ?? 0);
          totalViews += views;
          const postsRaw = row['top_posts'] as Object[] | undefined;
          const posts: UtmPostRow[] = [];
          if (postsRaw !== undefined) {
            for (let p = 0; p < postsRaw.length; p++) {
              const post = postsRaw[p] as Record<string, Object>;
              const utmPost: UtmPostRow = {
                title: String(post['title'] ?? ''),
                views: Number(post['views'] ?? 0)
              };
              posts.push(utmPost);
            }
          }
          const labels = row['labels'] as string[] | undefined;
          const name = labels !== undefined && labels.length > 0 ? labels.join(' / ') : String(row['key'] ?? '');
          const item: UtmDetailRow = { name: name, views: views, posts: posts };
          items.push(item);
        }
      }
      items.sort((a, b) => b.views - a.views);
      const summaryDate = String(json['date'] ?? date);
      const payload: UtmDetailPayload = { totalViews: totalViews, dateRange: summaryDate, items: items };
      const result: UtmDetailResult = { ok: true, payload: payload, error: undefined };
      return result;
    } catch (_e) {
      return { ok: false, payload: undefined, error: 'unexpected' };
    }
  }

  async fetchTopPosts(endpoint: string, period: string, max: number, date: string): Promise<TopPostsResult> {
    const site = await resolveStatsSite();
    if (site === undefined) {
      return { ok: false, rows: [], totalViews: 0, dateLabel: '', error: 'no_site' };
    }
    try {
      const topQuery = stringQuery();
      topQuery.period = period;
      topQuery.max = String(max);
      topQuery.date = date;
      const response = await wpComRestClient.getV11(`sites/${site.siteId}/stats/${endpoint}`, topQuery);
      if (!isHttpSuccess(response.statusCode)) {
        return { ok: false, rows: [], totalViews: 0, dateLabel: '', error: parseError(response.statusCode) };
      }
      const json = JSON.parse(response.body) as Record<string, Object>;
      const dateLabel = String(json['date'] ?? date);
      const daysObj = json['days'] as Record<string, Object> | undefined;
      let totalViews = 0;
      const rows: TopPostRow[] = [];
      if (daysObj !== undefined) {
        const dayKeys = Object.keys(daysObj);
        const targetKey = dayKeys.includes(date) ? date : dayKeys[dayKeys.length - 1];
        const day = daysObj[targetKey] as Record<string, Object> | undefined;
        if (day !== undefined) {
          totalViews = Number(day['total_views'] ?? 0);
          const postViews = day['postviews'] as Object[] | undefined;
          if (postViews !== undefined) {
            for (let i = 0; i < postViews.length; i++) {
              const p = postViews[i] as Record<string, Object>;
              const top: TopPostRow = {
                id: Number(p['id'] ?? 0),
                title: String(p['title'] ?? ''),
                views: Number(p['views'] ?? 0),
                href: String(p['href'] ?? ''),
                type: String(p['type'] ?? '')
              };
              rows.push(top);
            }
          }
        }
      }
      return { ok: true, rows, totalViews, dateLabel, error: undefined };
    } catch (_e) {
      return { ok: false, rows: [], totalViews: 0, dateLabel: '', error: 'unexpected' };
    }
  }

  async fetchCountryViews(period: string, max: number, date: string): Promise<CountryViewsResult> {
    const site = await resolveStatsSite();
    if (site === undefined) {
      return { ok: false, countries: [], totalViews: 0, error: 'no_site' };
    }
    try {
      const countryQuery = stringQuery();
      countryQuery.period = period;
      countryQuery.max = String(max);
      countryQuery.date = date;
      const response = await wpComRestClient.getV11(`sites/${site.siteId}/stats/location-views/country/`, countryQuery);
      if (!isHttpSuccess(response.statusCode)) {
        return { ok: false, countries: [], totalViews: 0, error: parseError(response.statusCode) };
      }
      const json = JSON.parse(response.body) as Record<string, Object>;
      const info = json['country-info'] as Record<string, Object> | undefined;
      const daysObj = json['days'] as Record<string, Object> | undefined;
      let totalViews = 0;
      const countries: LocationCountryRow[] = [];
      if (daysObj !== undefined) {
        const dayKeys = Object.keys(daysObj);
        const targetKey = dayKeys.includes(date) ? date : dayKeys[dayKeys.length - 1];
        const day = daysObj[targetKey] as Record<string, Object> | undefined;
        if (day !== undefined) {
          totalViews = Number(day['total_views'] ?? 0);
          const viewsRaw = day['views'] as Object[] | undefined;
          if (viewsRaw !== undefined) {
            for (let i = 0; i < viewsRaw.length; i++) {
              const v = viewsRaw[i] as Record<string, Object>;
              const code = String(v['country_code'] ?? '');
              const meta = info?.[code] as Record<string, Object> | undefined;
              const country: LocationCountryRow = {
                code: code,
                name: String(meta?.['full_name'] ?? code),
                views: Number(v['views'] ?? 0)
              };
              countries.push(country);
            }
          }
        }
      }
      return { ok: true, countries, totalViews, error: undefined };
    } catch (_e) {
      return { ok: false, countries: [], totalViews: 0, error: 'unexpected' };
    }
  }
}

export const statsRemoteRepository: StatsRemoteRepository = new StatsRemoteRepository();