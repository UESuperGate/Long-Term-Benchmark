export interface EditHistoryRevision {
  revId: number
  user: string
  comment: string
  contentMain: string
  timeStamp: string
  date: string
  time: string
  size: number
  diffSize: number
  minor: boolean
  isAnon: boolean
  isTemp: boolean
}

export interface EditHistoryStats {
  pageId: number
  createdYear: string
  allEdits: number
  userEdits: number
  anonEdits: number
  botEdits: number
  metrics: number[]
}
