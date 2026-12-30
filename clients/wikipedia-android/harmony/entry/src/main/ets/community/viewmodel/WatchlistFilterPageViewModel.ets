import { FilterGroup, FilterOption } from '../model/WatchlistFilterPage/FilterGroup'
import { watchlistFilters } from '../model/WatchlistPage/WatchlistItem'
import { wikipediaLanguages } from '../../configuration/viewmodel/WikipediaLanguagesPageViewModel'
import { CommunityPreferences } from '../../shared/CommunityPreferences'
import { common } from '@kit.AbilityKit'

@ObservedV2
export class WatchlistFilterPageViewModel {
  @Trace included: string[] = watchlistFilters.included.slice()
  @Trace excluded: string[] = watchlistFilters.excluded.slice()
  @Trace languages: string[] = wikipediaLanguages.codes.slice()
  private context?: common.Context

  async refresh(context?: common.Context): Promise<void> {
    if (context) this.context = context
    if (this.context) {
      watchlistFilters.included = await CommunityPreferences.strings(this.context,
        'filterWatchlistIncludedTypeCodesV2', watchlistFilters.defaults)
      watchlistFilters.excluded = await CommunityPreferences.strings(this.context,
        'filterWatchlistExcludedWikiCodes', [])
    }
    this.languages = this.context ? await CommunityPreferences.languages(this.context, wikipediaLanguages.codes) :
      wikipediaLanguages.codes.slice()
    this.included = watchlistFilters.included.slice()
    this.excluded = watchlistFilters.excluded.slice()
  }

  languageTitle(code: string): string {
    return wikipediaLanguages.title(code)
  }

  allSelected(): boolean {
    return this.languages.every((code: string) => !this.excluded.includes(code))
  }

  changed(): boolean {
    return this.excluded.length !== 0 || this.included.length !== watchlistFilters.defaults.length ||
      watchlistFilters.defaults.some((code: string) => !this.included.includes(code))
  }

  async reset(): Promise<void> {
    this.included = watchlistFilters.defaults.slice()
    this.excluded = []
    await this.save()
  }

  async toggleLanguage(code: string): Promise<void> {
    if (code === '') {
      this.excluded = this.excluded.length === 0 ? this.languages.slice() : []
    } else {
      this.excluded = this.toggle(this.excluded, code)
    }
    await this.save()
  }

  async choose(group: FilterGroup, code: string): Promise<void> {
    if (group.multiple) {
      this.included = this.toggle(this.included, code)
    } else {
      const siblings = group.options.map((option: FilterOption) => option.code)
      this.included = this.included.filter((item: string) => !siblings.includes(item)).concat(code)
    }
    await this.save()
  }

  private toggle(values: string[], code: string): string[] {
    return values.includes(code) ? values.filter((item: string) => item !== code) : values.concat(code)
  }

  private async save(): Promise<void> {
    watchlistFilters.included = this.included.slice()
    watchlistFilters.excluded = this.excluded.slice()
    if (this.context) {
      await CommunityPreferences.saveStrings(this.context, 'filterWatchlistIncludedTypeCodesV2', this.included)
      await CommunityPreferences.saveStrings(this.context, 'filterWatchlistExcludedWikiCodes', this.excluded)
    }
  }
}
