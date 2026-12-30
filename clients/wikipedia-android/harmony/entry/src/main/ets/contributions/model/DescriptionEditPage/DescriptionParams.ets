export interface EditSite {
  languageCode?: string
}

export interface EditTitle {
  displayText?: string
  text?: string
  description?: string
  wikiSite?: EditSite
}

export interface EditSummary {
  title?: string
  displayTitle?: string
  pageTitle?: EditTitle
  lang?: string
  description?: string
  extractHtml?: string
  thumbnailUrl?: string
}

export interface DescriptionParams {
  title?: EditTitle | string
  highlightText?: string
  sourceSummary?: EditSummary
  targetSummary?: EditSummary
  intentAction?: string
  action?: string
  invokeSource?: string
  description?: string
  inReviewing?: boolean
  editingAllowed?: boolean
  suggestions?: string[]
  preBeta?: boolean
  blp?: boolean
  editCount?: number
  detectedLanguage?: string
  voiceResult?: string
  captchaUrl?: string
  postError?: ResourceStr
  loadError?: ResourceStr
  suggestionError?: ResourceStr
}

export interface DescriptionResult {
  resultCode?: number
  extraSourceAddedContribution: string
  intentExtraInvokeSource: string
  intentExtraAction: string
}
