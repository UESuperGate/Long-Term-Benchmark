export interface RecentChange {
  curRev: number
  pageid: number
  title: string
  user: string
  anon: boolean
  date: string
  time: string
  parsedComment: string
  joinedTags: string
  diff: number
}

export interface PatrolFilterResult {
  count?: number
  langCode?: string
}

export interface HighlightPart {
  text: string
  matched: boolean
}
