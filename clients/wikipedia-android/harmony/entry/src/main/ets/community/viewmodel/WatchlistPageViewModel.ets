import { WatchlistItem, watchlistFilters } from '../model/WatchlistPage/WatchlistItem'
import { WatchlistRepository } from '../model/WatchlistPage/WatchlistRepository'
import { wikipediaLanguages } from '../../configuration/viewmodel/WikipediaLanguagesPageViewModel'
import { common } from '@kit.AbilityKit'
import { CommunityPreferences } from '../../shared/CommunityPreferences'

@ObservedV2
export class WatchlistPageViewModel {
  @Trace searching: boolean = false
  @Trace query: string = ''
  @Trace rows: WatchlistItem[] = []
  @Trace loading: boolean = true
  @Trace refreshing: boolean = false
  @Trace error: string = ''
  @Trace filterCount: number = 0
  @Trace languages: string[] = wikipediaLanguages.codes.slice()
  source: WatchlistItem[] = []
  private filtersLoaded: boolean = false
  async reload(context: common.Context, pull: boolean, expired: () => void, refreshLanguages: boolean = true): Promise<void> {
    if (refreshLanguages) this.languages = await CommunityPreferences.languages(context, wikipediaLanguages.codes)
    this.loading = true
    this.refreshing = pull
    this.error = ''
    this.source = []
    try {
      if (!this.filtersLoaded) {
        watchlistFilters.included = await CommunityPreferences.strings(context,
          'filterWatchlistIncludedTypeCodesV2', watchlistFilters.defaults)
        watchlistFilters.excluded = await CommunityPreferences.strings(context,
          'filterWatchlistExcludedWikiCodes', [])
        this.filtersLoaded = true
      }
      this.source = await WatchlistRepository.fetch(context, this.languages)
      this.loading = false
      this.refreshing = false
      this.update(this.query)
    } catch (error) {
      this.loading = false
      this.refreshing = false
      const message = String(error)
      if (message.includes('assertuserfailed') || message.includes('notloggedin')) expired()
      else this.error = message
    }
  }

  closeSearch(): boolean {
    if (!this.searching) {
      return false
    }
    this.searching = false
    this.update('')
    return true
  }

  update(value: string): void {
    this.query = value
    const term = value.trim().toLowerCase()
    this.filterCount = watchlistFilters.count(this.languages)
    this.rows = this.source.filter((item: WatchlistItem) =>
      !watchlistFilters.excluded.includes(item.language) &&
      [item.title, item.user, item.parsedComment].some((field: string) => field.toLowerCase().includes(term))
    ).sort((a: WatchlistItem, b: WatchlistItem) => b.timestamp - a.timestamp)
  }

  parts(value: string): string[] {
    const term = this.query.trim().toLowerCase()
    if (!term) {
      return [value]
    }
    const parts: string[] = []
    const lower = value.toLowerCase()
    let start = 0
    let match = lower.indexOf(term)
    while (match >= 0) {
      parts.push(value.slice(start, match), value.slice(match, match + term.length))
      start = match + term.length
      match = lower.indexOf(term, start)
    }
    parts.push(value.slice(start))
    return parts
  }

  firstOfDay(index: number): boolean {
    return index === 0 || new Date(this.rows[index].timestamp).toDateString() !==
      new Date(this.rows[index - 1].timestamp).toDateString()
  }
}
