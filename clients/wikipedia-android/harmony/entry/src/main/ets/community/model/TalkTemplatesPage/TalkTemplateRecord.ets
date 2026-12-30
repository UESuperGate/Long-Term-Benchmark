export interface TalkTemplateRecord {
  id: number
  type: number
  order: number
  title: string
  subject: string
  message: string
  exampleIndex: number
}

export interface TalkTemplatesArgs {
  pageTitle?: string
  title?: string
  namespace?: string
  templateManagement?: boolean
  savedMessages?: boolean
  fromRevisionId?: number
  toRevisionId?: number
}

export interface TalkTemplatesReplyResult {
  newRevisionId?: number
  subject?: string
  body?: string
  templateSaved?: boolean
  pageTitle?: string
  resultCode?: 'ok' | 'backFromTopic' | 'editSuccess' | 'saveTemplate'
}
