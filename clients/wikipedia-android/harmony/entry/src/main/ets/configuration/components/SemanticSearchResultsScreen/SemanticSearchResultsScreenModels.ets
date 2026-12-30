import { WikiPageTitle } from '../ArticleCard/ArticleCardModels'

export interface WikiCoordinates {
  lat: number
  lon: number
}

export interface WikiSearchResult {
  pageTitle: WikiPageTitle
  redirectFrom?: string
  type: string
  coordinates?: WikiCoordinates[]
  snippet?: string
  indexInApiCall?: number
  sectionTitle?: string
  editCounts?: number
  referenceCounts?: number
  lastUpdated?: string
}

export interface SemanticSearchState {
  languageCode: string
  loadingType: string
  items: WikiSearchResult[]
  error?: string
  feedbackVisible?: boolean
  selectedRating?: boolean
}
