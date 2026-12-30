import { common } from '@kit.AbilityKit'
import { i18n } from '@kit.LocalizationKit'
import { MediaWikiError, MediaWikiService } from '../../../shared/MediaWikiService'
import { WikiSite } from '../../../shared/WikiSite'
import { CommunityPreferences } from '../../../shared/CommunityPreferences'
import { WatchlistItem, watchlistFilters } from './WatchlistItem'

interface QueryFields { watchlist?: WatchlistEntry[] }
interface DataFields { code: string, html?: string, text?: string }


interface WatchlistEntry {
  title?: string
  user?: string
  anon?: boolean
  pageid?: number
  revid?: number
  timestamp?: string
  parsedcomment?: string
  oldlen?: number
  newlen?: number
  logtype?: string
  logdisplay?: string
  type?: string
}

interface WatchlistEnvelope {
  query?: QueryFields
  errors?: DataFields[]
}

export class WatchlistRepository {
  static async fetch(context: common.Context, languages: string[]): Promise<WatchlistItem[]> {
    const included = watchlistFilters.included
    const show: string[] = []
    const groups: string[][] = [
      ['allChanges', 'unseenChanges', 'seenChanges', 'unread', '!unread'],
      ['allEditors', 'bot', 'human', 'bot', '!bot'],
      ['allEdits', 'minorEdits', 'nonMinorEdits', 'minor', '!minor'],
      ['allUsers', 'registered', 'unregistered', '!anon', 'anon']
    ]
    groups.forEach((group: string[]) => {
      if (!included.includes(group[0])) {
        if (included.includes(group[1])) show.push(group[3])
        if (included.includes(group[2])) show.push(group[4])
      }
    })
    const types: string[] = []
    ;[['pageEdits', 'edit'], ['pageCreations', 'new'], ['categoryChanges', 'categorize'],
      ['wikidataEdits', 'external'], ['loggedActions', 'log']].forEach((pair: string[]) => {
      if (included.includes(pair[0])) types.push(pair[1])
    })
    const store = await CommunityPreferences.open(context)
    const install = await CommunityPreferences.installationId(context)
    const override = await store.get('mediaWikiBaseUri', '') as string
    const selected = (await CommunityPreferences.languages(context, languages))
      .filter((code: string) => !watchlistFilters.excluded.includes(code))
    const batches = await Promise.all(selected.map(async (code: string): Promise<WatchlistItem[]> => {
      const site = override ? WikiSite.fromUrl(override) : new WikiSite(code)
      const params = new Map<string, string>([
        ['action', 'query'], ['list', 'watchlist'], ['wllimit', '500'],
        ['wlprop', 'ids|title|flags|comment|parsedcomment|timestamp|sizes|user|loginfo'],
        ['assert', 'user'], ['wlshow', show.join('|')], ['wltype', types.join('|')]
      ])
      if (!included.includes('latestRevision')) params.set('wlallrev', '1')
      const headers = new Map<string, string>([
        ['User-Agent', 'WikipediaApp/1.0 HarmonyOS'], ['X-WMF-UUID', install],
        ['Accept-Language', code + ',' + i18n.System.getSystemLanguage() + ';q=0.9'],
        ['Cache-Control', 'no-cache']
      ])
      // cookie_map is supplied by the account layer; do not send cookies to unrelated hosts.
      const cookie = await CommunityPreferences.cookieHeader(context, site.authority)
      if (cookie) headers.set('Cookie', cookie)
      const result = await new MediaWikiService(site).query(params, headers)
      const payload = JSON.parse(result.body) as WatchlistEnvelope
      if (payload.errors?.length) {
        const auth = payload.errors.find((error) => error.code === 'assertuserfailed' || error.code === 'notloggedin')
        const error = auth ?? payload.errors[0]
        throw new MediaWikiError(`${error.code}: ${error.html ?? error.text ?? ''}`)
      }
      return (payload.query?.watchlist ?? []).map((entry: WatchlistEntry): WatchlistItem => {
        const timestamp = Date.parse(entry.timestamp ?? '')
        if (Number.isNaN(timestamp)) throw new MediaWikiError('Invalid watchlist timestamp')
        return { language: code, title: entry.title ?? '', user: entry.user ?? '', isAnon: entry.anon ?? false,
          pageId: entry.pageid ?? 0, revid: entry.revid ?? 0, timestamp: timestamp,
          parsedComment: entry.parsedcomment ?? '', oldlen: entry.oldlen ?? 0, newlen: entry.newlen ?? 0,
          logtype: entry.logtype ?? '', logdisplay: entry.logdisplay ?? '', changeType: entry.type ?? '' }
      })
    }))
    return batches.flat().sort((a: WatchlistItem, b: WatchlistItem) => b.timestamp - a.timestamp)
  }
}
