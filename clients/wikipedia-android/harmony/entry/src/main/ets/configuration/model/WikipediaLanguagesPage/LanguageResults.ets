export interface LanguageRequest {
  invokeSource: string
  appLanguageCodes?: string[]
}

export interface LanguageSelection {
  activityResultLangPositionData: number
}

export interface AddLanguageResult {
  addLanguageInteractions?: number
  languageSearched: boolean
}
