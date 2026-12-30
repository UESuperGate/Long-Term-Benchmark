export interface UserContribRow {
  revisionId: number
  pageId: number
  title: string
  comment: string
  minor: boolean
  top: boolean
  diffBytes: number
  date: string
  time: string
}

export interface UserContribStats {
  totalEdits: number
  registrationYear: string
  projectName: string
}
