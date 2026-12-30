import { WikiPageTitle } from '../../../configuration/components/ArticleCard/ArticleCardModels'

export interface CategoryArgs {
  title?: string | WikiPageTitle
  wikiSite?: string
  articles?: WikiPageTitle[]
  subcategories?: WikiPageTitle[]
  articleError?: string
  subcategoryError?: string
}

export interface CategoryHistoryEntry {
  title: WikiPageTitle
  source: number
}
