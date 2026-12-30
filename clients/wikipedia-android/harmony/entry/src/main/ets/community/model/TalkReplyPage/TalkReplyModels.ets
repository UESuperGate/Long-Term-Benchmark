export interface TalkReplyArgs {
  pageTitle?: string
  languageCode?: string
  parentSubject?: string
  topicId?: string
  topicHtml?: string
  item?: TalkReplyTopicItem
  topicAuthor?: string
  topicBody?: string
  subject?: string
  body?: string
  undoSubject?: string
  undoBody?: string
  fromDiff?: boolean
  selectedTemplateSubject?: string
  selectedTemplateBody?: string
  templateManagement?: boolean
  exampleTemplate?: boolean
  fromRevisionId?: number
  toRevisionId?: number
  invokeSource?: string
}

export interface TalkReplyTopicItem {
  id?: string
  author?: string
  html?: string
}

export interface TalkReplyResult {
  resultCode?: 'ok' | 'backFromTopic' | 'editSuccess' | 'saveTemplate'
  newRevisionId: number
  subject: string
  body: string
  topicId?: string
  templateSaved: boolean
}
