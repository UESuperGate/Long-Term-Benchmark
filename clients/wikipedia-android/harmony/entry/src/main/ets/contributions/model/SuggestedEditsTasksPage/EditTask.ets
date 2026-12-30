export interface EditTask {
  action: string
  title: Resource
  description: Resource
  icon: Resource
  translate?: string
  fresh?: boolean
}

// TODO(data-layer) Replace with contribution, account rights and language responses.
export class TaskProfile {
  total: number = 0
  home: number = 0
  languages: string[] = []
  wikiBlock: string = ''
  dataBlock: string = ''
  commonsBlock: string = ''
  patrol: boolean = false
  supportsImages: boolean = true
  disabled: boolean = false
  revertLevel: number = 0
  pauseUntil: string = ''
  tagsIntro: boolean = true
  patrolIntroSeen: boolean = false
  preBeta: boolean = false
  error: string = ''
}
