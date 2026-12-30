import { LanguageLink, LanguageSelection, LangLinksInput } from '../model/LangLinksPage/LanguageLink'
import { MediaWikiService } from '../../shared/MediaWikiService'
import { WikiSite } from '../../shared/WikiSite'

interface QueryFieldsDataFieldsDataFields { lang?: string; title?: string }
interface QueryFieldsDataFields { langlinks?: QueryFieldsDataFieldsDataFields[] }
interface QueryFields { pages?: QueryFieldsDataFields[] }
interface QueryFields2DataFields { varianttitles?: Record<string, string> }
interface QueryFields2 { pages?: QueryFields2DataFields[] }


const recent: string[] = []
const variants: Record<string, string[]> = {
  'ban': ['ban-bali', 'ban-x-dharma', 'ban-x-palmleaf', 'ban-x-pku'],
  'crh': ['crh-cyrl', 'crh-latn'], 'gan': ['gan-hans', 'gan-hant'],
  'iu': ['ike-cans', 'ike-latn'], 'ku': ['ku-arab', 'ku-latn'],
  'mni': ['mni', 'mni-beng'], 'sh': ['sh-cyrl', 'sh-latn'],
  'shi': ['shi-latn', 'shi-tfng'], 'sr': ['sr-ec', 'sr-el'],
  'tg': ['tg', 'tg-latn'], 'tly': ['tly', 'tly-cyrl'],
  'uz': ['uz-cyrl', 'uz-latn'], 'wuu': ['wuu-hans', 'wuu-hant'],
  'zgh': ['zgh', 'zgh-latn'],
  'zh': ['zh-cn', 'zh-hans', 'zh-hant', 'zh-hk', 'zh-mo', 'zh-my', 'zh-sg', 'zh-tw']
}
const renamed: Record<string, string> = {
  'nb': 'no', 'be-x-old': 'be-tarask', 'yue': 'zh-yue',
  'lzh': 'zh-classical', 'nan': 'zh-min-nan'
}

@ObservedV2
export class LangLinksPageViewModel {
  @Trace query: string = ''
  @Trace loading: boolean = true
  @Trace error: string = ''
  @Trace rows: LanguageLink[] = []
  private input: LangLinksInput = {}
  private entries: LanguageLink[] = []
  private generation: number = 0

  open(input: LangLinksInput): void {
    this.input = input
    this.fetch(input.languageError ?? '')
  }

  cancel(): void {
    this.generation++
  }

  fetch(error: string = ''): void {
    const generation = ++this.generation
    this.loading = true
    this.error = ''
    this.load(error).then((links: LanguageLink[]) => {
      if (generation !== this.generation) return
      this.entries = links
      this.filter('')
      this.loading = false
    }).catch((reason: Error) => {
      if (generation !== this.generation) return
      this.entries = []
      this.rows = []
      this.error = reason.message || 'An error occurred'
      this.loading = false
    })
  }

  private async load(forcedError: string): Promise<LanguageLink[]> {
    if (forcedError) throw new Error(forcedError)
    const article = this.input.argTitle ?? this.input
    const title = article.title || article.displayText || article.pageTitle || ''
    if (!title) throw new Error('Missing article title')
    const code = article.languageCode || article.wikiSite || 'en'
    const appCode = this.input.appLanguageCodes?.[0] || 'en'
    const linkParams = new Map<string, string>([
      ['action', 'query'], ['prop', 'langlinks'], ['lllimit', '500'],
      ['redirects', ''], ['converttitles', ''], ['titles', title.replace(/ /g, '_')]
    ])
    const siteParams = new Map<string, string>([
      ['action', 'sitematrix'], ['smtype', 'language'],
      ['smlangprop', 'code|name|localname'], ['maxage', '86400'], ['smaxage', '86400']
    ])
    const responses = await Promise.all([
      new MediaWikiService(new WikiSite(code)).query(linkParams),
      new MediaWikiService(new WikiSite(appCode)).query(siteParams)
    ])
    const linkData = JSON.parse(responses[0].body) as LangLinksResponse
    const siteData = JSON.parse(responses[1].body) as SiteMatrixResponse
    if (!linkData.query) throw new Error('Missing language query')
    const names = new Map<string, string>()
    const sites = siteData.sitematrix ?? {}
    Object.keys(sites).forEach((key: string) => {
      const site = sites[key]
      if (typeof site !== 'number' && site.code) names.set(site.code, site.localname || site.name || site.code)
    })
    const output: LanguageLink[] = []
    const links = linkData.query.pages?.[0]?.langlinks ?? []
    for (const link of links) {
      const lang = link.lang || ''
      if (!lang) continue
      const targetCodes = variants[lang] ?? [renamed[lang] ?? lang]
      for (const targetCode of targetCodes) {
        if (targetCode === code) continue
        const localized = names.get(targetCode) || names.get(lang) || targetCode
        output.push(new LanguageLink(targetCode, localized, localized, link.title || 'Main Page'))
      }
    }
    for (const parent of Object.keys(variants)) {
      if (!variants[parent].includes(code)) continue
      for (const variant of variants[parent]) {
        if (variant === code || variant === 'zh-hans' || variant === 'zh-hant' || code.includes(variant)) continue
        const localized = names.get(variant) || variant
        output.push(new LanguageLink(variant, localized, localized, title))
      }
    }
    output.sort((a: LanguageLink, b: LanguageLink) => this.rank(a.code) - this.rank(b.code))
    const parents = new Set<string>()
    output.forEach((entry: LanguageLink) => {
      const parent = Object.keys(variants).find((item: string) => variants[item].includes(entry.code))
      if (parent) parents.add(parent)
    })
    await Promise.all(Array.from(parents).map(async (parent: string) => {
      const params = new Map<string, string>([
        ['action', 'query'], ['prop', 'info|description|pageimages'], ['pilicense', 'any'],
        ['inprop', 'varianttitles|displaytitle'], ['redirects', '1'],
        ['pithumbsize', '330'], ['titles', title.replace(/ /g, '_')]
      ])
      const result = await new MediaWikiService(new WikiSite(parent)).query(params)
      const parsed = JSON.parse(result.body) as VariantResponse
      const titles = parsed.query?.pages?.[0]?.varianttitles ?? {}
      output.forEach((entry: LanguageLink) => {
        if (titles[entry.code]) entry.article = titles[entry.code]
      })
    }))
    return output
  }

  private rank(code: string): number {
    const index = recent.indexOf(code)
    return index < 0 ? recent.length : index
  }

  filter(value: string): void {
    this.query = value
    const term = value.toLowerCase()
    if (term.length) {
      this.rows = this.entries.filter((entry: LanguageLink) =>
        entry.localized.toLowerCase().includes(term) || entry.canonical.toLowerCase().includes(term))
      return
    }
    // TODO(data-layer) Read the app language preference.
    const codes = this.input.appLanguageCodes ?? ['en']
    const preferred: LanguageLink[] = []
    const others: LanguageLink[] = []
    for (const entry of this.entries) {
      if (codes.includes(entry.code) || (entry.code === 'no' && codes.includes('nb')) ||
        (entry.code === 'be-tarask' && codes.includes('be-x-old'))) {
        preferred.push(entry)
      } else {
        others.push(entry)
      }
    }
    if (preferred.length) {
      preferred.unshift(new LanguageLink('preferred', '', '', '', $r('app.string.langlinks_your_wikipedia_languages')))
    }
    if (others.length) {
      others.unshift(new LanguageLink('all', '', '', '', $r('app.string.languages_list_all_text')))
    }
    this.rows = preferred.concat(others)
  }

  select(entry: LanguageLink): LanguageSelection {
    const index = recent.indexOf(entry.code)
    if (index >= 0) {
      recent.splice(index, 1)
    }
    recent.unshift(entry.code)
    return {
      title: entry.article, languageCode: entry.code, wikiSite: entry.code,
      prevId: this.input.argNumber ?? -1, source: 6
    }
  }

}

interface LangLinksResponse {
  query?: QueryFields
}
interface SiteMatrixResponse {
  sitematrix?: Record<string, SiteMatrixItem | number>
}
interface SiteMatrixItem {
  code?: string
  localname?: string
  name?: string
}
interface VariantResponse {
  query?: QueryFields2
}
