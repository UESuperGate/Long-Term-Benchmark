import { MediaWikiService } from '../../../shared/MediaWikiService'
import { WikiSite } from '../../../shared/WikiSite'
import { EditHistoryRevision, EditHistoryStats } from './EditHistoryRevision'

interface SlotsFieldsMainFields { content?: string }
interface SlotsFields { main?: SlotsFieldsMainFields }
interface QueryFields { pages?: Page[] }
interface ContinueFields { rvcontinue?: string }


interface Revision { revid?: number; user?: string; parsedcomment?: string; comment?: string; timestamp?: string;
  size?: number; minor?: boolean; anon?: boolean; slots?: SlotsFields }
interface Page { pageid?: number; revisions?: Revision[] }
interface Result { query?: QueryFields; continue?: ContinueFields }
export interface HistoryBatch { rows: EditHistoryRevision[]; next: string; pageId: number }

export class EditHistoryRepository {
  static async batch(siteCode: string, title: string, continuation: string = ''): Promise<HistoryBatch> {
    const service = new MediaWikiService(new WikiSite(siteCode))
    const params = new Map<string, string>([
      ['action', 'query'], ['prop', 'revisions'], ['titles', title], ['rvlimit', '500'],
      ['rvdir', 'older'], ['rvslots', 'main'], ['rvprop', 'ids|timestamp|size|flags|comment|parsedcomment|user']
    ])
    if (continuation) params.set('rvcontinue', continuation)
    const result = JSON.parse((await service.query(params)).body) as Result
    const page = result.query?.pages?.[0]
    const revisions = page?.revisions ?? []
    const rows = revisions.map((revision: Revision, index: number): EditHistoryRevision => {
      const stamp = revision.timestamp ?? ''
      const time = new Date(stamp)
      if (Number.isNaN(time.getTime())) throw new Error('Invalid revision time')
      return { revId: revision.revid ?? 0, user: revision.user ?? '', comment: revision.parsedcomment ?? revision.comment ?? '',
        contentMain: revision.slots?.main?.content ?? '', timeStamp: stamp,
        date: time.toLocaleDateString(), time: time.toLocaleTimeString(undefined, { hour: '2-digit', minute: '2-digit' }),
        size: revision.size ?? 0, diffSize: (revision.size ?? 0) - (revisions[index + 1]?.size ?? revision.size ?? 0),
        minor: revision.minor ?? false, isAnon: revision.anon ?? false,
        isTemp: /^~\d{4}-/.test(revision.user ?? '') }
    })
    return { rows: rows, next: result.continue?.rvcontinue ?? '', pageId: page?.pageid ?? 0 }
  }

  static stats(pageId: number, rows: EditHistoryRevision[]): EditHistoryStats {
    const oldest = rows[rows.length - 1]
    return { pageId: pageId, createdYear: oldest ? new Date(oldest.timeStamp).getFullYear().toString() : '',
      allEdits: rows.length, userEdits: rows.filter((row: EditHistoryRevision) => !row.isAnon).length,
      anonEdits: rows.filter((row: EditHistoryRevision) => row.isAnon).length, botEdits: 0, metrics: [] }
  }
}
