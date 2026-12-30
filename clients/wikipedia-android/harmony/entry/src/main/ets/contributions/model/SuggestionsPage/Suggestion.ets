export interface SuggestionParams {
  intentAction?: string
  action?: string
  languages?: string[]
  state?: string
  loggedIn?: boolean
  rollbackRights?: boolean
  candidates?: SuggestionPatrolCandidate[]
  langCode?: string
}

export interface SuggestionPatrolCandidate {
  curRev: number
  pageid: number
  title: string
  user: string
  date: string
  time: string
}

export interface SuggestionResult {
  resultCode?: number
  extraSourceAddedContribution?: string
  addedContribution?: string
  extraRevId?: number
  revId?: number
}

export interface PatrolDiffLine { type: number; lineNumber: number; text: string }

@ObservedV2
export class Suggestion {
  title: string
  image: ResourceStr
  caption: string
  filename: string
  extract: string
  pageId: number = 0
  source: string = ''
  projects: string[] = []
  reason: string = ''
  startedAt: number = 0
  revisionId: number = 0
  previousRevisionId: number = 0
  author: string = ''
  timestamp: string = ''
  targetTitle: string = ''
  targetDescription: string = ''
  previousAuthor: string = ''
  previousTimestamp: string = ''
  latestRevisionId: number = 0
  byteDifference: number = 0
  damageScore: number = -1
  intentScore: number = -1
  @Trace diffLines: PatrolDiffLine[] = []
  @Trace contribution: string = ''
  @Trace tags: string[] = []
  @Trace chosen: string[] = []
  @Trace published: boolean = false
  @Trace watched: boolean = false
  @Trace thanked: boolean = false
  @Trace revision: number = 3
  @Trace state: string = 'ready'

  constructor(title: string, image: ResourceStr, caption: string, filename: string, extract: string, tags: string[]) {
    this.title = title
    this.image = image
    this.caption = caption
    this.filename = filename
    this.extract = extract
    this.tags = tags
  }

  toggle(tag: string): void {
    if (!this.tags.includes(tag)) this.tags = [tag, ...this.tags]
    this.chosen = this.chosen.includes(tag) ? this.chosen.filter((item: string) => item !== tag) : [...this.chosen, tag]
  }
}
