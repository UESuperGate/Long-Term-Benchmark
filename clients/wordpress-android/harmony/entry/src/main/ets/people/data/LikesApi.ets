import { wpComRestClient } from '../../connectivity/WpComRestClient';
import { EngagedPerson } from '../../notifications/components/NotificationsDetailPage/EngagedPeopleContent';

export const LIKES_PAGE_SIZE: number = 20;

export type LikesTargetKind = 'post' | 'comment';

export interface LikesFetchResult {
  people: EngagedPerson[];
  hasMore: boolean;
}

function parsePerson(raw: Record<string, Object>): EngagedPerson {
  const preferred = raw['preferred_blog'] as Record<string, Object> | undefined;
  const person: EngagedPerson = {
    id: String(raw['ID'] ?? ''),
    name: String(raw['name'] ?? ''),
    login: String(raw['login'] ?? ''),
    avatarUrl: String(raw['avatar_URL'] ?? ''),
    bio: String(raw['bio'] ?? ''),
    siteId: Number(raw['site_ID'] ?? 0),
    siteTitle: preferred ? String(preferred['name'] ?? '') : '',
    siteUrl: preferred ? String(preferred['url'] ?? '') : '',
    blavatarUrl: preferred ? String(preferred['icon'] ?? '') : ''
  };
  return person;
}

export class LikesApi {
  static async fetchLikes(
    kind: LikesTargetKind,
    siteId: number,
    itemId: number,
    before?: string,
    excludeIds?: string[]
  ): Promise<LikesFetchResult> {
    const base = kind === 'post'
      ? `sites/${siteId}/posts/${itemId}/likes/`
      : `sites/${siteId}/comments/${itemId}/likes/`;
    const query = {} as Record<string, string>;
    query.number = String(LIKES_PAGE_SIZE);
    if (before !== undefined && before.length > 0) {
      query['before'] = before;
    }
    if (excludeIds !== undefined) {
      for (let i = 0; i < excludeIds.length; i++) {
        query[`exclude[${i}]`] = excludeIds[i];
      }
    }
    const response = await wpComRestClient.getV12(base, query);
    const json = JSON.parse(response.body) as Record<string, Object>;
    const likesRaw = json['likes'] as Object[] | null | undefined;
    const people: EngagedPerson[] = [];
    if (likesRaw !== undefined && likesRaw !== null) {
      for (let i = 0; i < likesRaw.length; i++) {
        people.push(parsePerson(likesRaw[i] as Record<string, Object>));
      }
    }
    const hasMore = people.length >= LIKES_PAGE_SIZE;
    return { people, hasMore };
  }
}