export interface MediaResult {
  extraImageTitle?: string
  resultImageCaption?: string
  resultImageAlt?: string
  resultImageSize?: string
  resultImageType?: string
  resultImagePos?: string
}

export interface EditArgs extends MediaResult {
  title?: string
  wikiSite?: string
  sectionId?: number
  sectionAnchor?: string
  sectionHighlightText?: string
  invokeSource?: string
  imageTitle?: string
  imageSource?: string
  imageSourceProjects?: string
  attemptInsertIntoInfobox?: boolean
  sectionWikitext?: string
  editingAllowed?: boolean
  editNotices?: string[]
  tempAccountsEnabled?: boolean
  watched?: boolean
  revId?: number
  previewHtml?: string
  fetchError?: string
  saveResponse?: string
  captchaImage?: string
  errorMessage?: string
  summaries?: EditSummary[]
}

export interface EditSummary {
  summary: string
  lastUsed: number
}

export interface TemplateResult {
  resultWikiText: string
}

export interface LinkResult {
  extraReturnLinkTitle: string
}

export interface EditResult {
  extraSectionId: number
  extraRevId: number
}

export class EditPreferences {
  autoNotices: boolean = true
  tooltipSeen: boolean = false
  accountSeen: boolean = false
  talkPrompt: boolean = true
  syntax: boolean = true
  monospace: boolean = false
  lineNumbers: boolean = false
  typingSuggestions: boolean = true
  sizeMultiplier: number = 0
}
