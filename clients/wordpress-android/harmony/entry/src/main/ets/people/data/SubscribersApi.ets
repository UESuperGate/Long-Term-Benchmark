import { wpComRestClient } from '../../connectivity/WpComRestClient';
import { SubscriberDetailData } from '../../statistics/viewmodel/SubscribersDetailPageViewModel';
import { SubscriberListItem } from '../viewmodel/SubscribersListPageViewModel';

export const SUBSCRIBERS_PAGE_SIZE: number = 25;

export interface SubscribersListResponse {
  items: SubscriberListItem[];
  hasMore: boolean;
}

interface SubscriberImportBody {
  emails: string[];
}

interface SubscriberStatsPartial {
  hasStats: boolean;
  emailsSent: number;
  uniqueOpens: number;
  uniqueClicks: number;
}

function stringQuery(): Record<string, string> {
  return {} as Record<string, string>;
}

function mapSubscriber(raw: Record<string, Object>): SubscriberListItem {
  const item = new SubscriberListItem();
  item.userId = Number(raw['user_id'] ?? raw['ID'] ?? 0);
  item.subscriptionId = Number(raw['subscription_id'] ?? 0);
  item.name = String(raw['display_name'] ?? '');
  item.email = String(raw['email'] ?? raw['user_email'] ?? '');
  item.avatar = String(raw['avatar'] ?? raw['avatar_URL'] ?? '');
  item.status = String(raw['subscription_status'] ?? '');
  item.dateSubscribed = String(raw['date_subscribed'] ?? '');
  item.dateSubscribedRaw = String(raw['date_subscribed_gmt'] ?? raw['date_subscribed'] ?? '');
  const type = String(raw['subscription_type'] ?? '');
  if (type.includes('email')) {
    item.subscriptionType = 'email';
  } else if (type.includes('reader')) {
    item.subscriptionType = 'reader';
  } else {
    item.subscriptionType = type;
  }
  item.raw = raw;
  return item;
}

export class SubscribersApi {
  static async listSubscribers(
    siteId: number,
    page: number,
    search: string,
    filter: string,
    sort: string,
    ascending: boolean
  ): Promise<SubscribersListResponse> {
    const query = stringQuery();
    query.page = String(page);
    query.per_page = String(SUBSCRIBERS_PAGE_SIZE);
    query.search = search;
    query.sort_order = ascending ? 'asc' : 'desc';
    query.include = 'country';
    if (filter === 'email') {
      query.filter = 'email_subscriber';
    } else if (filter === 'reader') {
      query.filter = 'reader_subscriber';
    }
    if (sort === 'name') {
      query.sort = 'name';
    } else if (sort === 'date' || sort.length === 0) {
      query.sort = 'date_subscribed';
    }
    const response = await wpComRestClient.getV2(`sites/${siteId}/subscribers`, query);
    const json = JSON.parse(response.body) as Record<string, Object>;
    const subsRaw = json['subscribers'] as Object[] | undefined;
    const items: SubscriberListItem[] = [];
    if (subsRaw !== undefined) {
      for (let i = 0; i < subsRaw.length; i++) {
        items.push(mapSubscriber(subsRaw[i] as Record<string, Object>));
      }
    }
    const result: SubscribersListResponse = { items, hasMore: items.length >= SUBSCRIBERS_PAGE_SIZE };
    return result;
  }

  static async addSubscribers(siteId: number, emails: string[]): Promise<number> {
    const body: SubscriberImportBody = { emails };
    const response = await wpComRestClient.postV2(`sites/${siteId}/subscribers/import`, JSON.stringify(body));
    const json = JSON.parse(response.body) as Record<string, Object>;
    return Number(json['upload_id'] ?? 0);
  }

  static async fetchSubscriberStats(siteId: number, subscriptionId: number): Promise<Partial<SubscriberDetailData>> {
    const query = stringQuery();
    query.subscription_id = String(subscriptionId);
    const response = await wpComRestClient.getV2(`sites/${siteId}/individual-subscriber-stats`, query);
    const json = JSON.parse(response.body) as Record<string, Object>;
    const stats: SubscriberStatsPartial = {
      hasStats: true,
      emailsSent: Number(json['emails_sent'] ?? 0),
      uniqueOpens: Number(json['unique_opens'] ?? 0),
      uniqueClicks: Number(json['unique_clicks'] ?? 0)
    };
    return stats;
  }

  static async deleteSubscriber(siteId: number, item: SubscriberListItem): Promise<boolean> {
    const emptyBody = '';
    if (item.subscriptionType === 'email') {
      await wpComRestClient.postV11(`sites/${siteId}/email-followers/${item.subscriptionId}/delete`, emptyBody);
    } else {
      await wpComRestClient.postV11(`sites/${siteId}/followers/${item.userId}/delete`, emptyBody);
    }
    return true;
  }

  static toDetail(item: SubscriberListItem): SubscriberDetailData {
    const detail = new SubscriberDetailData();
    detail.displayName = item.name;
    detail.emailAddress = item.email;
    detail.avatar = item.avatar;
    detail.dateSubscribed = item.dateSubscribed;
    detail.subscriptionStatus = item.status;
    detail.userId = item.userId;
    detail.subscriptionId = item.subscriptionId;
    detail.subscriptionType = item.subscriptionType;
    detail.rawSubscriber = item;
    const raw = item.raw;
    if (raw !== undefined) {
      detail.country = String(raw['country'] ?? '');
      detail.url = String(raw['url'] ?? raw['site_url'] ?? '');
      const plansRaw = raw['plans'] as Object[] | undefined;
      if (plansRaw !== undefined) {
        for (let i = 0; i < plansRaw.length; i++) {
          const p = plansRaw[i] as Record<string, Object>;
          const planTitle = String(p['title'] ?? p['name'] ?? '');
          detail.plans.push({ title: planTitle });
        }
      }
    }
    return detail;
  }
}