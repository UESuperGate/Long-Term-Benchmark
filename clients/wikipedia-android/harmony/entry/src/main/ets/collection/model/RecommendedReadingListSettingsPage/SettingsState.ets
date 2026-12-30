export type DiscoverFrequency = 'DAILY' | 'WEEKLY' | 'MONTHLY'
export type DiscoverSource = 'INTERESTS' | 'READING_LIST' | 'HISTORY'
export type DiscoverResetStatus = 'idle' | 'loading' | 'error' | 'success'

export interface DiscoverSourceResult {
  source?: DiscoverSource
  changed?: boolean
}
