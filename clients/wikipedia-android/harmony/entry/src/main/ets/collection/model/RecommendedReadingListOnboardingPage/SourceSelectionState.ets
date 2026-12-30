interface RecommendedSourceSession { source: RecommendedSource }
export type RecommendedSource = 'INTERESTS' | 'READING_LIST' | 'HISTORY'

// Keeps the chosen source visible across the settings and onboarding destinations.
export const recommendedSourceSession: RecommendedSourceSession = { source: 'INTERESTS' }

export interface RecommendedSourceArgs {
  fromSettings?: boolean
  startFromSourceSelection?: boolean
  selectedSource?: RecommendedSource
  savedPageCount?: number
  historyCount?: number
  state?: 'ready' | 'loading' | 'error'
}
