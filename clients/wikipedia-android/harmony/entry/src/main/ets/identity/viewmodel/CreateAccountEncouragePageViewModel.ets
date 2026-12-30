import { RoutePayload } from '../../launch/RoutePayload'
import { CollectionStore } from '../../collection/model/CollectionStore'
import { mainShell } from '../../launch/MainShell'

interface DataFields { timestamp: number }
interface DataFields2 { timestamp: number }
interface DataFields3 { timestamp: number, lang: string, apiTitle: string }

@ObservedV2
export class CreateAccountEncouragePageViewModel {
  @Trace readingDays: number = 0
  @Trace savedArticles: number = 0
  @Trace recentReads: number = 0
  static eligible(): boolean {
    if (mainShell.accountName && !mainShell.temporary) return false
    const count = CollectionStore.getNumber('createAccountEncourageImpressions', 0)
    if (count >= 2) return false
    let history: Array<DataFields> = []
    try { history = JSON.parse(CollectionStore.getString('historyEntries', '[]')) as Array<DataFields2> }
    catch (_) { return false }
    const days = Array.from(new Set(history.map(item => new Date(item.timestamp).toDateString())))
      .map(day => new Date(day).getTime()).sort((a, b) => a - b)
    if (count === 0) {
      const limit = Date.now() - 7 * 86400000
      return days.some((older, i) => older <= limit && days.some((newer, j) =>
        j > i && newer - older >= 86400000 && newer - older <= 13 * 86400000))
    }
    const last = CollectionStore.getString('createAccountEncourageLastImpressionDate')
    const next = new Date(last + 'T00:00:00').getTime() + 86400000
    return Number.isFinite(next) && days.filter(day => day > next).length >= 2
  }

  recordImpression(): void {
    CollectionStore.setNumber('createAccountEncourageImpressions',
      CollectionStore.getNumber('createAccountEncourageImpressions', 0) + 1)
    const now = new Date()
    CollectionStore.setString('createAccountEncourageLastImpressionDate',
      new Date(now.getTime() - now.getTimezoneOffset() * 60000).toISOString().slice(0, 10))
    const unique = new Set<string>()
    CollectionStore.readArticles().filter(item => item.status !== 2).forEach(item =>
      unique.add(`${item.wiki}:${item.lang}:${item.namespace}:${item.apiTitle}`))
    this.savedArticles = unique.size
    try {
      const history = JSON.parse(CollectionStore.getString('historyEntries', '[]')) as
        Array<DataFields3>
      const start = new Date(new Date().getFullYear(), 0, 1).getTime()
      this.readingDays = new Set(history.filter(item => item.timestamp > start)
        .map(item => new Date(item.timestamp).toDateString())).size
      this.recentReads = new Set(history.filter(item => item.timestamp > Date.now() - 2592000000)
        .map(item => `${item.lang}:${item.apiTitle}`)).size
    } catch (_) { this.readingDays = 0; this.recentReads = 0; this.savedArticles = 0 }
  }

  close(stack: NavPathStack): void {
    CollectionStore.setNumber('createAccountEncourageImpressions', 100)
    stack.pop()
  }

  createAccount(stack: NavPathStack): void {
    stack.pushPathByName('LoginPage', { login_request_source: 'encourage', create_account_first: true } as RoutePayload,
      (info: PopInfo) => {
        if (info.result === 1) {
          stack.pop()
        }
      })
  }

  yearTitle(): Resource {
    return this.readingDays > 1 ?
      $r('app.plural.create_account_encourage_year_in_review_title', this.readingDays, this.readingDays) :
      $r('app.string.create_account_encourage_year_in_review_title_zero')
  }

  savedTitle(): Resource {
    return this.savedArticles > 1 ?
      $r('app.plural.create_account_encourage_saved_articles_title', this.savedArticles, this.savedArticles) :
      $r('app.string.create_account_encourage_saved_articles_title_zero')
  }

  activityTitle(): Resource {
    return this.recentReads > 1 ?
      $r('app.plural.create_account_encourage_activity_title', this.recentReads, this.recentReads) :
      $r('app.string.create_account_encourage_activity_title_zero')
  }
}
