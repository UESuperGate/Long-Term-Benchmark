import { MediaWikiService } from '../../../shared/MediaWikiService'
import { WikiSite } from '../../../shared/WikiSite'
import { UserContribRow, UserContribStats } from './UserContribRow'

interface QueryFieldsDataFields { content?: string }
interface QueryFields { usercontribs?: Contribution[]; users?: User[];
  allmessages?: QueryFieldsDataFields[] }
interface ContinueFields { uccontinue?: string }


interface Contribution { revid?: number; pageid?: number; title?: string; comment?: string; timestamp?: string;
  minor?: boolean; top?: boolean; sizediff?: number }
interface User { editcount?: number; registration?: string }
interface ResponseData { query?: QueryFields; continue?: ContinueFields }
export interface ContributionBatch { rows: UserContribRow[]; next: string }

export class UserContribRepository {
  static async stats(siteCode: string, userName: string): Promise<UserContribStats> {
    const site = new WikiSite(siteCode)
    const params = new Map<string, string>([['action', 'query'], ['list', 'users'],
      ['usprop', 'editcount|groups|registration|rights'], ['meta', 'allmessages'],
      ['ususers', userName], ['ammessages', `project-localized-name-${site.dbName()}`]])
    const response = JSON.parse((await new MediaWikiService(site).query(params)).body) as ResponseData
    const user = response.query?.users?.[0]
    return { totalEdits: user?.editcount ?? -1, registrationYear: user?.registration ?
      new Date(user.registration).getFullYear().toString() : '',
      projectName: response.query?.allmessages?.[0]?.content || site.dbName() }
  }

  static async batch(siteCode: string, userName: string, excluded: number[], next: string = ''): Promise<ContributionBatch> {
    const namespaces = [0, 1, 2, 3].filter((value: number) => !excluded.includes(value))
    if (!namespaces.length) return { rows: [], next: '' }
    const params = new Map<string, string>([['action', 'query'], ['list', 'usercontribs'],
      ['ucprop', 'ids|title|timestamp|comment|size|flags|sizediff|tags'],
      ['ucuser', userName], ['uclimit', '500'], ['ucnamespace', namespaces.join('|')]])
    if (next) params.set('uccontinue', next)
    const response = JSON.parse((await new MediaWikiService(new WikiSite(siteCode)).query(params)).body) as ResponseData
    return { rows: (response.query?.usercontribs ?? []).map((entry: Contribution): UserContribRow => {
      const time = new Date(entry.timestamp ?? '')
      if (Number.isNaN(time.getTime())) throw new Error('Invalid contribution time')
      return { revisionId: entry.revid ?? 0, pageId: entry.pageid ?? 0, title: entry.title ?? '',
        comment: entry.comment ?? '', minor: entry.minor ?? false, top: entry.top ?? false,
        diffBytes: entry.sizediff ?? 0, date: time.toLocaleDateString(),
        time: time.toLocaleTimeString(undefined, { hour: '2-digit', minute: '2-digit' }) }
    }), next: response.continue?.uccontinue ?? '' }
  }
}
