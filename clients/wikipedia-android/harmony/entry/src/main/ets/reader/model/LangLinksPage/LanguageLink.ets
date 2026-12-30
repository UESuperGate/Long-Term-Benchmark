import { ArticleInput } from '../PagePage/Article'

export interface LangLinksInput extends ArticleInput {
  argTitle?: ArticleInput
  argNumber?: number
  languageLinks?: LanguageLink[]
  appLanguageCodes?: string[]
  languageError?: string
}

export interface LanguageSelection extends ArticleInput {
  prevId: number
  source: number
}

export class LanguageLink {
  code: string
  localized: string
  canonical: string
  article: string
  header?: Resource

  constructor(code: string, localized: string, canonical: string, article: string, header?: Resource) {
    this.code = code
    this.localized = localized
    this.canonical = canonical
    this.article = article
    this.header = header
  }

  key(): string {
    return JSON.stringify([this.code, this.localized, this.canonical, this.article])
  }
}
