import { common } from '@kit.AbilityKit'
import { MediaWikiService } from '../../../shared/MediaWikiService'
import { WikiSite } from '../../../shared/WikiSite'
import { CommunityPreferences } from '../../../shared/CommunityPreferences'
import { Notice, NoticeLink } from './Notice'

interface NoticeDetails { header?: string; body?: string; links?: DataFieldsLinksFields }
interface TitleFields { full?: string }
interface TimestampFields { utciso8601?: string }
interface DataFieldsLinksFields { primary?: ServerLink; secondary?: ServerLink[] }
interface DataFields { header?: string; body?: string; links?: DataFieldsLinksFields }
interface QueryFieldsNotificationsFields { list?: ServerNotice[]; continue?: string }
interface QueryFields { notifications?: QueryFieldsNotificationsFields }
interface DataFields2QueryFieldsTokensFields { csrftoken?: string }
interface DataFields2QueryFields { tokens?: DataFields2QueryFieldsTokensFields }
interface DataFields2 { query?: DataFields2QueryFields }


interface ServerLink { url?: string; label?: string; icon?: string | boolean; tooltip?: string }
interface ServerNotice { id?: number; wiki?: string; category?: string; type?: string; read?: string | null;
  title?: TitleFields; timestamp?: TimestampFields;
  content?: NoticeDetails;
  '*'?: DataFields }
interface Envelope { query?: QueryFields }
export interface NoticeBatch { items: Notice[]; next: string }

export class NotificationRepository {
  private static async headers(context: common.Context, site: WikiSite): Promise<Map<string, string>> {
    const install = await CommunityPreferences.installationId(context)
    const headers = new Map<string, string>([['Cache-Control', 'no-cache'],
      ['User-Agent', 'WikipediaApp/1.0 HarmonyOS'], ['X-WMF-UUID', install],
      ['Accept-Language', site.languageCode]])
    const cookie = await CommunityPreferences.cookieHeader(context, site.authority)
    if (cookie) headers.set('Cookie', cookie)
    return headers
  }

  private static link(source?: ServerLink, fallbackTitle: string = ''): NoticeLink | undefined {
    if (!source) return undefined
    const url = source.url?.startsWith('//') ? `https:${source.url}` : source.url ?? ''
    const titleMatch = url.match(/\/wiki\/([^?#]+)/)
    const title = titleMatch ? decodeURIComponent(titleMatch[1]).replace(/_/g, ' ') : fallbackTitle
    const diffMatch = url.match(/[?&]diff=(\d+)/)
    return new NoticeLink(source.label ?? '', title, url,
      typeof source.icon === 'string' ? source.icon : '', source.tooltip ?? '',
      false, diffMatch ? Number(diffMatch[1]) : 0, title.startsWith('User:'))
  }

  static async fetch(context: common.Context, language: string, continuation: string = ''): Promise<NoticeBatch> {
    const site = new WikiSite(language)
    const params = new Map<string, string>([['action', 'query'], ['meta', 'notifications'],
      ['notformat', 'model'], ['notlimit', 'max'], ['notwikis', '*'], ['notfilter', 'read|!read']])
    if (continuation) params.set('notcontinue', continuation)
    const result = JSON.parse((await new MediaWikiService(site).query(params,
      await NotificationRepository.headers(context, site))).body) as Envelope
    const notification = result.query?.notifications
    const items = (notification?.list ?? []).map((entry: ServerNotice): Notice => {
      const details = (JSON.parse(JSON.stringify(entry)) as Record<string, NoticeDetails>)['*'] ?? entry.content
      const wiki = entry.wiki ?? ''
      const code = wiki.endsWith('wiki') ? wiki.substring(0, wiki.length - 4) : wiki
      const stamp = entry.timestamp?.utciso8601 ?? ''
      const label = stamp ? new Date(stamp).toLocaleString() : ''
      const secondary = (details?.links?.secondary ?? []).slice(0, 2)
        .map((link: ServerLink) => NotificationRepository.link(link, entry.title?.full ?? '')!)
      return new Notice(entry.id ?? 0, code, entry.category ?? entry.type ?? '', details?.header ?? '',
        details?.body ?? '', entry.title?.full ?? '', label, entry.read === null || entry.read === undefined,
        NotificationRepository.link(details?.links?.primary, entry.title?.full ?? ''), secondary)
    })
    const store = await CommunityPreferences.open(context)
    const previous = await NotificationRepository.cached(context)
    const merged = previous.filter((old: Notice) => !items.some((fresh: Notice) => fresh.key() === old.key()))
      .concat(items)
    await store.put('g9_notification_cache', JSON.stringify(merged))
    await store.flush()
    return { items: merged, next: notification?.continue ?? '' }
  }

  static async cached(context: common.Context): Promise<Notice[]> {
    try {
      const raw = await (await CommunityPreferences.open(context)).get('g9_notification_cache', '[]') as string
      return (JSON.parse(raw) as Notice[]).map((item: Notice) => {
        const main = item.primary ? new NoticeLink(item.primary.label, item.primary.title, item.primary.url,
          item.primary.icon, item.primary.tooltip, item.primary.external, item.primary.revision,
          item.primary.userPage) : undefined
        const secondary = (item.secondary ?? []).map((link: NoticeLink) => new NoticeLink(link.label, link.title,
          link.url, link.icon, link.tooltip, link.external, link.revision, link.userPage))
        return new Notice(item.id, item.wiki, item.category, item.header, item.body, item.source,
          item.timeLabel, item.unread, main, secondary)
      })
    } catch (_) { return [] }
  }

  static async mark(context: common.Context, language: string, items: Notice[], unread: boolean): Promise<void> {
    const groups = new Map<string, Notice[]>()
    items.forEach((item: Notice) => groups.set(item.wiki, (groups.get(item.wiki) ?? []).concat(item)))
    for (const pair of groups) {
      const code = pair[0]
      const group = pair[1]
      const site = new WikiSite(code || language)
      const service = new MediaWikiService(site)
      const headers = await NotificationRepository.headers(context, site)
      const tokenData = JSON.parse((await service.query(new Map<string, string>([
        ['action', 'query'], ['meta', 'tokens'], ['type', 'csrf']
      ]), headers)).body) as DataFields2
      const token = tokenData.query?.tokens?.csrftoken
      if (token === undefined) throw new Error('Notification token missing')
      await service.postForm(new Map<string, string>([['action', 'echomarkread']]),
        new Map<string, string>([['token', token], [unread ? 'unreadlist' : 'list',
          group.map((item: Notice) => String(item.id)).join('|')]]), headers)
    }
    const cached = await NotificationRepository.cached(context)
    cached.forEach((item: Notice) => {
      if (items.some((target: Notice) => target.key() === item.key())) item.unread = unread
    })
    const store = await CommunityPreferences.open(context)
    await store.put('g9_notification_cache', JSON.stringify(cached))
    await store.flush()
  }
}
