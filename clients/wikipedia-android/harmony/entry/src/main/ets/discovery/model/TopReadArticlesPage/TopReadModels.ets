import { WikiPageTitle } from '../../../configuration/components/ArticleCard/ArticleCardModels'

interface Titles {
  canonical?: string
  display?: string
}

interface Thumbnail {
  source?: string
}

export interface TopReadSummary {
  titles?: Titles
  title?: string
  displayTitle?: string
  description?: string
  extract?: string
  thumbnail?: Thumbnail
  thumbnailUrl?: string
  availableOffline?: boolean
}

interface TopRead {
  date: string
  articles: TopReadSummary[]
}

interface Site {
  languageCode: string
}

interface TopReadCard {
  articles: TopRead
  site: Site
}

export interface TopReadArgs {
  item?: TopReadCard
}

export interface TopReadHistory {
  title: WikiPageTitle
  source: number
}
