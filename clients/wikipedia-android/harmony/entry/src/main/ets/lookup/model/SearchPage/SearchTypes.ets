import { WikiSearchResult } from '../../../configuration/components/SemanticSearchResultsScreen/SemanticSearchResultsScreenModels'

export interface RecentSearch {
  text: string
  timestamp: number
}

export interface SearchArgs {
  invokeSource?: string
  query?: string
  returnLink?: boolean
  articleTitle?: string
  showSnackbarMessage?: Resource
  languages?: string[]
  semanticEnabled?: boolean
  results?: WikiSearchResult[]
  semanticResults?: WikiSearchResult[]
  searchError?: string
  semanticError?: string
  counts?: number[]
  saved?: string[]
  semanticSearchId?: string
}

export interface LanguageSelection {
  activityResultLangPositionData?: number
  languages?: string[]
}
