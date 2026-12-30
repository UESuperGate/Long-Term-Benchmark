import { WikiReadingList } from '../../../configuration/components/ReadingListItemView/ReadingListItemViewModels'
import { WikiPageTitle } from '../../../configuration/components/ArticleCard/ArticleCardModels'

export class ListArticle {
  wiki: string = ''
  namespace: number = 0
  displayTitle: string = ''
  apiTitle: string = ''
  description?: string
  thumbUrl?: string
  listId: number = 0
  id: number = 0
  mtime: number = Date.now()
  atime: number = this.mtime
  offline: number = 0
  status: number = 0
  sizeBytes: number = 0
  lang: string = ''
  revId: number = 0
  remoteId: number = 0
  progress: number = 0
  read: boolean = false
  unavailable: boolean = false
}

export function pageTitle(a: ListArticle): WikiPageTitle {
  return { wikiSite: a.wiki, text: a.apiTitle, displayText: a.displayTitle, description: a.description, thumbUrl: a.thumbUrl }
}

export interface ReadingArgs {
  readingListMode?: string
  readingListId?: number
  readingListTitle?: string
  invokeSource?: string
  description?: string
  articles?: ListArticle[]
  lists?: WikiReadingList[]
  state?: string
  fromExternal?: boolean
  recommendedEnabled?: boolean
  notifications?: boolean
  onboardingShown?: boolean
  tooltipShown?: boolean
  needsWifiConfirmation?: boolean
}
