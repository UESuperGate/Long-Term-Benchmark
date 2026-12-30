import { i18n, resourceManager } from '@kit.LocalizationKit'
import { wikipediaLanguages } from './WikipediaLanguagesPageViewModel'
import { AddLanguageResult } from '../model/WikipediaLanguagesPage/LanguageResults'
import { LanguageItem } from '../model/AddLanguagesListPage/LanguageItem'
import { common } from '@kit.AbilityKit'
import { SettingsStore } from '../model/SettingsStore'
import { MediaWikiService } from '../../shared/MediaWikiService'
import { WikiSite } from '../../shared/WikiSite'

interface SiteMatrixLanguage {
  code?: string
  name?: string
  localname?: string
}

interface SiteMatrixResponse {
  sitematrix?: Record<string, SiteMatrixLanguage | number>
}

@ObservedV2
export class AddLanguagesListPageViewModel {
  @Trace query: string = ''
  @Trace loading: boolean = true
  @Trace error: string = ''
  @Trace rows: LanguageItem[] = []
  private searched: boolean = false
  private suggestions: LanguageItem[] = []
  private remaining: LanguageItem[] = []

  async load(manager: resourceManager.ResourceManager, context: common.UIAbilityContext): Promise<void> {
    this.loading = true
    this.error = ''
    try {
      const codes = await manager.getStringArrayValue($r('app.strarray.preference_language_keys'))
      const names = await manager.getStringArrayValue($r('app.strarray.preference_language_local_names'))
      const canonical = await manager.getStringArrayValue($r('app.strarray.preference_language_canonical_names'))
      const override = SettingsStore.readString(context, 'mediaWikiBaseUri')
      const site = override ? WikiSite.fromUrl(override) : new WikiSite(wikipediaLanguages.codes[0] || 'en')
      const query = new Map<string, string>()
      query.set('action', 'sitematrix')
      query.set('smtype', 'language')
      query.set('smlangprop', 'code|name|localname')
      query.set('maxage', '86400')
      query.set('smaxage', '86400')
      const response = JSON.parse((await new MediaWikiService(site).query(query)).body) as SiteMatrixResponse
      const remoteNames = new Map<string, string>()
      if (response.sitematrix) {
        Object.keys(response.sitematrix).forEach((key: string) => {
          const entry = response.sitematrix![key]
          if (typeof entry === 'object' && entry.code && entry.localname && !remoteNames.has(entry.code)) {
            remoteNames.set(entry.code, entry.localname)
          }
        })
      }
      const preferred = i18n.System.getPreferredLanguageList().map((tag: string) => tag.split('-')[0])
      const recent = SettingsStore.readString(context, 'languageMru').split(',').filter((code: string) => !!code)
      const showDeveloper = SettingsStore.readBoolean(context, 'showDeveloperSettings', false)
      this.suggestions = []
      this.remaining = []
      codes.forEach((code: string, index: number) => {
        if (wikipediaLanguages.codes.includes(code) || (!showDeveloper &&
          (code.startsWith('test') || code === 'zh-hans' || code === 'zh-hant'))) {
          return
        }
        const name = names[index] || code
        const item: LanguageItem = {
          code: code,
          localName: name.charAt(0).toUpperCase() + name.slice(1),
          canonicalName: remoteNames.get(code) || canonical[index] || code
        }
        if (preferred.includes(code)) {
          this.suggestions.push(item)
        } else {
          this.remaining.push(item)
        }
      })
      this.remaining.sort((a: LanguageItem, b: LanguageItem) => {
        const ia = recent.indexOf(a.code)
        const ib = recent.indexOf(b.code)
        if (ia < 0 && ib < 0) return 0
        if (ia < 0) return 1
        if (ib < 0) return -1
        return ia - ib
      })
      this.filter()
    } catch (reason) {
      this.error = String(reason)
    } finally {
      this.loading = false
    }
  }

  search(value: string): void {
    this.searched = true
    this.query = value
    this.filter()
  }

  private fold(value: string): string {
    return value.normalize('NFD').replace(/[\u0300-\u036f]/g, '').toLowerCase()
  }

  private section(items: LanguageItem[], title: Resource, term: string): LanguageItem[] {
    const matches = items.filter((item: LanguageItem) => !term || item.code.toLowerCase().includes(term) ||
      this.fold(item.localName).includes(term) || this.fold(item.canonicalName).includes(term))
    if (matches.length > 0) {
      matches.unshift({ code: '', localName: '', canonicalName: '', header: title })
    }
    return matches
  }

  private filter(): void {
    const term = this.fold(this.query)
    this.rows = this.section(this.suggestions, $r('app.string.languages_list_suggested_text'), term)
      .concat(this.section(this.remaining, $r('app.string.languages_list_all_text'), term))
  }

  finish(stack: NavPathStack, context: common.UIAbilityContext, code?: string): void {
    const result: AddLanguageResult = { languageSearched: this.searched }
    wikipediaLanguages.load(context)
    if (code) {
      wikipediaLanguages.add(code)
      result.addLanguageInteractions = 1
    }
    stack.pop(result)
  }
}
