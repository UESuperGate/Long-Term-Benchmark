import { UserContribFilterOption, userContribNamespaces } from '../model/UserContribFilterPage/UserContribFilterOption'
import { CommunityPreferences } from '../../shared/CommunityPreferences'
import { wikipediaLanguages } from '../../configuration/viewmodel/WikipediaLanguagesPageViewModel'
import { common } from '@kit.AbilityKit'

export interface UserContribFilterResult {
  languageCode: string
  excludedFilterCount: number
  excludedNamespaces: number[]
}

@ObservedV2
export class UserContribFilterPageViewModel {
  @Trace languageCodes: string[] = wikipediaLanguages.codes.slice()
  @Trace languageCode: string = 'en'
  @Trace appLanguageCode: string = 'en'
  @Trace excludedNamespaces: number[] = []
  @Trace revision: number = 0
  private context?: common.Context

  async load(context: common.Context): Promise<void> {
    this.context = context
    this.languageCodes = await CommunityPreferences.languages(context, wikipediaLanguages.codes)
    this.appLanguageCode = this.languageCodes[0] ?? 'en'
    const store = await CommunityPreferences.open(context)
    this.languageCode = await store.get('userContribFilterLangCode', this.appLanguageCode) as string
    const values = await CommunityPreferences.strings(context, 'userContribFilterNamespaces', [])
    this.excludedNamespaces = values.map((value: string) => Number(value))
      .filter((value: number) => Number.isInteger(value) && value >= 0 && value <= 3)
  }

  namespaces(): UserContribFilterOption[] {
    return userContribNamespaces(this.appLanguageCode)
  }

  languageTitle(code: string): string {
    // TODO(data-layer) Resolve this through LanguageState.getWikiLanguageName.
    if (code === 'en') return 'English'
    return code
  }

  async selectWiki(code: string): Promise<void> {
    this.languageCode = code
    this.revision++
    if (this.context) {
      const store = await CommunityPreferences.open(this.context)
      await store.put('userContribFilterLangCode', code)
      await store.flush()
    }
  }

  namespaceEnabled(code: number): boolean {
    return !this.excludedNamespaces.includes(code)
  }

  allNamespacesEnabled(): boolean {
    return !this.namespaces().some((item: UserContribFilterOption) => this.excludedNamespaces.includes(item.code))
  }

  async toggleNamespace(code: number): Promise<void> {
    if (code === -1) {
      // Android first tap excludes all four when none or only some are excluded.
      this.excludedNamespaces = this.excludedNamespaces.length < this.namespaces().length
        ? this.namespaces().map((item: UserContribFilterOption) => item.code) : []
    } else {
      this.excludedNamespaces = this.excludedNamespaces.includes(code)
        ? this.excludedNamespaces.filter((item: number) => item !== code)
        : [...this.excludedNamespaces, code]
    }
    this.revision++
    if (this.context) await CommunityPreferences.saveStrings(this.context, 'userContribFilterNamespaces',
      this.excludedNamespaces.map((value: number) => String(value)))
  }

  async refreshAfterLanguageSelection(): Promise<void> {
    this.languageCodes = this.context ? await CommunityPreferences.languages(this.context, wikipediaLanguages.codes) :
      wikipediaLanguages.codes.slice()
    if (!this.languageCodes.includes(this.languageCode) && this.languageCode !== 'commons' &&
      this.languageCode !== 'wikidata') await this.selectWiki(this.languageCodes[0] ?? 'en')
    this.revision++
  }

  result(): UserContribFilterResult {
    return {
      languageCode: this.languageCode,
      excludedFilterCount: this.excludedNamespaces.length,
      excludedNamespaces: this.excludedNamespaces.slice()
    }
  }
}
