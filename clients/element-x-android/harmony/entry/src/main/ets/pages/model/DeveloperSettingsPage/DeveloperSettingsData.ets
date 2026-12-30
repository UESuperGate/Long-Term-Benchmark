import { AppDeveloperSettingsState } from '../../../components/AppDeveloperSettingsView/AppDeveloperSettingsViewModels'

export interface DatabaseSizeRow {
  name: string
  size: string
}

export interface DeveloperSettingsData {
  appSettings?: AppDeveloperSettingsState
  deviceId?: string
  isEnterpriseBuild?: boolean
  brandColor?: string
  cacheSize?: string
  cacheLoading?: boolean
  databaseSizes?: DatabaseSizeRow[]
  databaseSizesLoading?: boolean
  clearCacheAction?: string
  markAllRoomsAsReadAction?: string
  pushRulesAction?: string
  pushRulesError?: string
}
