import { NoticeFilters } from '../model/NotificationPage/Notice'
import { FilterOption, notificationCategories } from '../model/NotificationFilterPage/FilterOption'
import { CommunityPreferences } from '../../shared/CommunityPreferences'
import { wikipediaLanguages } from '../../configuration/viewmodel/WikipediaLanguagesPageViewModel'
import { common } from '@kit.AbilityKit'

@ObservedV2
export class NotificationFilterPageViewModel {
  @Trace wikiCodes: string[] = wikipediaLanguages.codes.concat(['commons', 'wikidata'])
  @Trace excludedWikis: string[] = []
  @Trace excludedTypes: string[] = []
  @Trace revision: number = 0
  readonly categories: FilterOption[] = notificationCategories
  private context?: common.Context

  async load(filters: NoticeFilters, context: common.Context): Promise<void> {
    this.context = context
    this.wikiCodes = (await CommunityPreferences.languages(context, wikipediaLanguages.codes))
      .concat(['commons', 'wikidata'])
    this.excludedWikis = await CommunityPreferences.strings(context, 'filterNotificationExcludedWikiCodes', [])
    this.excludedTypes = await CommunityPreferences.strings(context, 'filterNotificationExcludedTypeCodes', [])
    this.save(filters)
    this.revision++
  }

  languageTitle(code: string): string {
    if (code === 'en') return 'English'
    return code
  }

  wikiEnabled(code: string): boolean {
    return !this.excludedWikis.includes(code)
  }

  typeEnabled(code: string): boolean {
    return !this.excludedTypes.includes(code)
  }

  allWikisEnabled(): boolean {
    return !this.wikiCodes.some((code: string) => this.excludedWikis.includes(code))
  }

  allTypesEnabled(): boolean {
    return !this.categories.some((option: FilterOption) => this.excludedTypes.includes(option.code))
  }

  async toggleWiki(code: string): Promise<void> {
    if (code.length === 0) {
      this.excludedWikis = this.excludedWikis.length === 0 ? this.wikiCodes.slice() : []
    } else {
      this.excludedWikis = this.excludedWikis.includes(code)
        ? this.excludedWikis.filter((item: string) => item !== code)
        : [...this.excludedWikis, code]
    }
    this.revision++
    await this.persist()
  }

  async toggleType(code: string): Promise<void> {
    if (code.length === 0) {
      this.excludedTypes = this.excludedTypes.length === 0
        ? this.categories.map((option: FilterOption) => option.code) : []
    } else {
      this.excludedTypes = this.excludedTypes.includes(code)
        ? this.excludedTypes.filter((item: string) => item !== code)
        : [...this.excludedTypes, code]
    }
    this.revision++
    await this.persist()
  }

  private async persist(): Promise<void> {
    if (!this.context) return
    await CommunityPreferences.saveStrings(this.context, 'filterNotificationExcludedWikiCodes', this.excludedWikis)
    await CommunityPreferences.saveStrings(this.context, 'filterNotificationExcludedTypeCodes', this.excludedTypes)
  }

  save(filters: NoticeFilters): void {
    filters.notificationExcludedWikiCodes = this.excludedWikis.slice()
    filters.notificationExcludedTypeCodes = this.excludedTypes.slice()
  }
}
