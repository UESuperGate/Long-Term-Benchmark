import { WikiPageTitle } from '../../../configuration/components/ArticleCard/ArticleCardModels'

export interface NewsLink {
  title: string
  displayTitle?: string
  description?: string
  thumbnailUrl?: string
  availableOffline?: boolean
}

export interface NewsItem {
  story: string
  links: NewsLink[]
}

export interface NewsArgs {
  item: NewsItem
  wikiSite: string
}

export interface NewsHistory {
  title: WikiPageTitle
  source: number
}
