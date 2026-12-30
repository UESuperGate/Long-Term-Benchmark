import { WikiPageTitle } from '../ArticleCard/ArticleCardModels'

export class WikiReadingList {
  listTitle: string = ''
  description?: string
  mtime: number = Date.now()
  atime: number = this.mtime
  id: number = 0
  sizeBytes: number = 0
  dirty: boolean = true
  remoteId: number = 0
  pages: WikiPageTitle[] = []
  selected: boolean = false
  offlineCount?: number
}

export interface ReadingListCallbacks {
  onExport?: (list: WikiReadingList) => void
  onClick?: (list: WikiReadingList) => void
  onRename?: (list: WikiReadingList) => void
  onDelete?: (list: WikiReadingList) => void
  onSaveAllOffline?: (list: WikiReadingList) => void
  onRemoveAllOffline?: (list: WikiReadingList) => void
  onSelectList?: (list: WikiReadingList) => void
  onChecked?: (list: WikiReadingList) => void
  onShare?: (list: WikiReadingList) => void
  onSaveToList?: (list: WikiReadingList) => void
  onNotification?: () => void
  onCustomize?: () => void
  onAbout?: () => void
}
