import { MediaWikiService } from '../../../shared/MediaWikiService'
import { WikiSite } from '../../../shared/WikiSite'
import { RevisionDiffLine } from './RevisionDiffLine'
import { common } from '@kit.AbilityKit'
import { CommunityPreferences } from '../../../shared/CommunityPreferences'

interface QueryFieldsUserinfoFields { rights?: string[] }
interface QueryFields { pages?: WikiPage[]; userinfo?: QueryFieldsUserinfoFields }
interface DataFieldsQueryFields { tokens?: Record<string, string> }
interface DataFields { query?: DataFieldsQueryFields }


interface Revision { revid?: number; parentid?: number; user?: string; timestamp?: string; parsedcomment?: string; size?: number }
interface WikiPage { pageid?: number; lastrevid?: number; watched?: boolean; watchlistexpiry?: string; revisions?: Revision[] }
interface QueryResponse { query?: QueryFields }
interface DiffRow { type?: number; lineNumber?: number; text?: string }
interface DiffResponse { diff?: DiffRow[] }

export interface EditDetailsData {
  pageId: number
  watched: boolean
  expiry: boolean
  rollback: boolean
  from: Revision
  to: Revision
  fromId: number
  toId: number
  canGoForward: boolean
  lines: RevisionDiffLine[]
}

export class EditDetailsRepository {
  static async nextRevision(siteCode: string, pageId: number, currentId: number): Promise<number> {
    const params = new Map<string, string>([['action', 'query'], ['prop', 'info|revisions'],
      ['rvslots', 'main'], ['rvprop', 'ids|timestamp|size|flags|comment|parsedcomment|user|oresscores'],
      ['rvdir', 'newer'], ['pageids', String(pageId)], ['rvlimit', '2'], ['rvstartid', String(currentId)]])
    const result = JSON.parse((await new MediaWikiService(new WikiSite(siteCode)).query(params)).body) as QueryResponse
    return result.query?.pages?.[0]?.revisions?.find((item: Revision) => (item.revid ?? 0) > currentId)?.revid ?? 0
  }

  private static async headers(context: common.Context, site: WikiSite): Promise<Map<string, string>> {
    const headers = new Map<string, string>([['Cache-Control', 'no-cache']])
    const cookie = await CommunityPreferences.cookieHeader(context, site.authority)
    if (cookie) headers.set('Cookie', cookie)
    return headers
  }

  static async write(context: common.Context, siteCode: string, action: string, tokenType: string,
    fields: Map<string, string>): Promise<string> {
    const site = new WikiSite(siteCode)
    const service = new MediaWikiService(site)
    const headers = await EditDetailsRepository.headers(context, site)
    const tokenResult = JSON.parse((await service.query(new Map<string, string>([
      ['action', 'query'], ['meta', 'tokens'], ['type', tokenType]
    ]), headers)).body) as DataFields
    const token = tokenResult.query?.tokens?.[`${tokenType}token`]
    if (token === undefined) throw new Error('Missing action token')
    fields.set('token', token)
    return (await service.postForm(new Map<string, string>([['action', action]]), fields, headers)).body
  }

  static async load(siteCode: string, title: string, pageId: number, fromId: number, toId: number): Promise<EditDetailsData> {
    const service = new MediaWikiService(new WikiSite(siteCode))
    const info = new Map<string, string>([
      ['action', 'query'], ['prop', 'info'], ['converttitles', ''], ['redirects', ''],
      ['inprop', 'watched'], ['meta', 'userinfo'], ['uiprop', 'rights|editcount'], ['titles', title]
    ])
    const infoResult = JSON.parse((await service.query(info, new Map([['Cache-Control', 'no-cache']]))).body) as QueryResponse
    const page = infoResult.query?.pages?.[0]
    if (!page) throw new Error('Revision page not found')
    const target = toId > 0 ? toId : page.lastrevid ?? 0
    const revisionParams = new Map<string, string>([
      ['action', 'query'], ['prop', 'info|revisions'], ['rvslots', 'main'],
      ['rvprop', 'ids|timestamp|size|flags|comment|parsedcomment|user|oresscores'],
      ['rvdir', 'older'], ['pageids', String(pageId > 0 ? pageId : page.pageid ?? 0)],
      ['rvlimit', '2'], ['rvstartid', String(target)]
    ])
    const revisionResult = JSON.parse((await service.query(revisionParams)).body) as QueryResponse
    const revisions = revisionResult.query?.pages?.[0]?.revisions ?? []
    if (!revisions.length) throw new Error('Revision not found')
    const to = revisions[0]
    let from = revisions[1] ?? revisions[0]
    if (fromId > 0 && fromId !== from.revid) {
      const previous = new Map<string, string>(revisionParams)
      previous.set('rvstartid', String(fromId))
      const result = JSON.parse((await service.query(previous)).body) as QueryResponse
      from = result.query?.pages?.[0]?.revisions?.[0] ?? from
    }
    const actualFrom = fromId > 0 ? fromId : to.parentid ?? from.revid ?? 0
    const actualTo = to.revid ?? target
    const url = actualFrom > 0 ? service.site.coreRestUrl(`revision/${actualFrom}/compare/${actualTo}`) :
      service.site.coreRestUrl(`revision/${actualTo}`)
    const diff = JSON.parse((await service.get(url)).body) as DiffResponse
    const lines: RevisionDiffLine[] = (diff.diff ?? []).map((row: DiffRow, index: number) => {
      const line = new RevisionDiffLine()
      line.id = index
      line.lineStart = row.lineNumber ?? 0
      line.lineEnd = row.lineNumber ?? 0
      line.text = row.text ?? ''
      line.type = row.type === 3 ? 'added' : row.type === 1 ? 'removed' : 'same'
      return line
    })
    return { pageId: page.pageid ?? pageId, watched: page.watched ?? false,
      expiry: !!page.watchlistexpiry && page.watchlistexpiry !== 'infinity',
      rollback: (infoResult.query?.userinfo?.rights ?? []).includes('rollback'),
      from: from, to: to, fromId: actualFrom, toId: actualTo,
      canGoForward: (page.lastrevid ?? actualTo) > actualTo, lines: lines }
  }
}
