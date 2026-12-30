export interface AppDeveloperSettingsState {
  isDeveloperModeEnabled: boolean
  features: FeatureUiModel[]
  rageshakeState: RageshakePreferencesState
  customElementCallBaseUrlState: Object
  tracingLogLevel: Object
  tracingLogPacks: Object[]
  gitBranch: string
  gitSha: string
  eventSink: Object
}

export interface FeatureUiModel {
  key: string
  title: string
  description?: string
  icon?: Object
  isEnabled: boolean
}

export interface RageshakePreferencesState {
  isFeatureEnabled: boolean
  isEnabled: boolean
  isSupported: boolean
  sensitivity: number
  eventSink: Object
}
