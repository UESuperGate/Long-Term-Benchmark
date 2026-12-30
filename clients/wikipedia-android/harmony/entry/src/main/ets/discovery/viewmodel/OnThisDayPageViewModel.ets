import { DayArticle, DayEvent, DayParams } from '../model/OnThisDayPage/DayEvent'
import { mainShell } from '../../launch/MainShell'
import { pasteboard } from '@kit.BasicServicesKit'
import { systemShare } from '@kit.ShareKit'
import { uniformTypeDescriptor } from '@kit.ArkData'
import { common } from '@kit.AbilityKit'

@ObservedV2
export class OnThisDayPageViewModel {
  @Trace date: Date = new Date()
  @Trace pending: Date = new Date()
  @Trace month: number = 0
  @Trace events: DayEvent[] = []
  @Trace loading: boolean = true
  @Trace errorType: string = ''
  @Trace wikiSite: string = 'en'
  @Trace selected?: DayArticle
  year: number = -1
  invokeSource: string = ''
  private timer: number = -1
  private tabs: DayArticle[] = []

  start(args: DayParams, scroll: (index: number) => void): void {
    this.wikiSite = typeof args.wikiSite === 'string' && args.wikiSite ? args.wikiSite : 'en'
    this.year = args.year ?? -1
    this.invokeSource = args.invokeSource ?? ''
    const date = new Date()
    date.setDate(date.getDate() - (args.age ?? 0))
    this.load(date, scroll, args.errorType)
  }

  cancel(): void {
    clearTimeout(this.timer)
  }

  load(date: Date, scroll: (index: number) => void, errorType: string = ''): void {
    this.cancel()
    this.date = new Date(2016, date.getMonth(), date.getDate())
    this.loading = true
    this.errorType = ''
    // TODO(data-layer) Replace fixture with getOnThisDay(month + 1, day).allEvents().
    this.timer = setTimeout(() => {
      this.loading = false
      this.errorType = errorType
      if (errorType) {
        return
      }
      this.events = [
        { year: 1958, text: 'NASA begins operations.', pages: [
          { title: 'NASA', description: 'United States space agency',
            thumbnailUrl: 'https://upload.wikimedia.org/wikipedia/commons/thumb/e/e5/NASA_logo.svg/330px-NASA_logo.svg.png' },
          { title: 'Space exploration' }
        ] },
        { year: 1894, text: 'Thomas Edison films American sharpshooter Annie Oakley.', pages: [
          { title: 'Annie Oakley', description: 'American sharpshooter' },
          { title: 'Thomas Edison', description: 'American inventor' }
        ] },
        { year: 1869, text: 'The first postcards are issued in Austria-Hungary.', pages: [{ title: 'Postcard' }] },
        { year: -331, text: 'Alexander the Great defeats Darius III at the Battle of Gaugamela.', pages: [] }
      ]
      if (this.year !== -1) {
        const index = this.events.findIndex((event: DayEvent) => event.year === this.year)
        this.timer = setTimeout(() => scroll(Math.max(0, index)), 500)
      }
    }, 500)
  }

  openCalendar(): void {
    this.pending = this.date
    this.month = this.date.getMonth()
  }

  days(): number[] {
    const values: number[] = []
    const last = new Date(2016, this.month + 1, 0).getDate()
    for (let i = 1; i <= last; i++) {
      values.push(i)
    }
    return values
  }

  matches(date: Date, month: number, day: number): boolean {
    return date.getMonth() === month && date.getDate() === day
  }

  label(date: Date, short: boolean = false): string {
    return new Intl.DateTimeFormat(undefined, { month: short ? 'short' : 'long', day: 'numeric' }).format(date)
  }

  monthName(): string {
    return new Intl.DateTimeFormat(undefined, { month: 'long' }).format(new Date(2016, this.month, 1))
  }

  yearLabel(year: number): string {
    const date = new Date()
    date.setFullYear(year < 0 ? year + 1 : year, 1, 1)
    return new Intl.DateTimeFormat(undefined, { year: 'numeric', era: year < 0 ? 'short' : undefined }).format(date)
  }

  elapsed(year: number): string {
    return new Intl.RelativeTimeFormat(this.language(), { numeric: 'auto' }).format(year - new Date().getFullYear(), 'year')
  }

  private language(): string {
    const prefix = this.wikiSite.replace(/^https?:\/\//, '').split('.')[0]
    return /^[a-z]{2,3}(-[a-zA-Z]+)*$/.test(prefix) ? prefix : 'en'
  }

  private url(page: DayArticle): string {
    return 'https://' + this.language() + '.wikipedia.org/wiki/' + encodeURIComponent(page.title.replace(/ /g, '_'))
  }

  async copy(page: DayArticle): Promise<void> {
    await pasteboard.getSystemPasteboard().setData(pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, this.url(page)))
  }

  share(page: DayArticle, context: common.UIAbilityContext): void {
    const data = new systemShare.SharedData({
      utd: uniformTypeDescriptor.UniformDataType.PLAIN_TEXT, content: this.url(page), title: page.title
    })
    new systemShare.ShareController(data).show(context, {}).catch(() => {})
  }

  background(page: DayArticle): void {
    // TODO(data-layer) Replace with TabUtil.openInNewBackgroundTab.
    this.tabs.push(page)
    mainShell.tabCount++
  }
}
