export type FeedConfigurationType = 'INTERESTS' | 'LOCATION' | 'READING_HISTORY' | 'LANGUAGES'

export interface FeedConfigurationItem {
  type: FeedConfigurationType
  title: Resource
  description: Resource
  icon: Resource
}

export interface PersonalizationResult {
  interestsUpdated?: boolean
}
