export interface ReadingListItemActionsData {
  pageId: number
  displayTitle: string
  readingListName: string
  readingListSize: number
  customCollectionCount: number
  offline: boolean
  hasActionMode: boolean
}

export type ReadingListItemAction = 'toggleOffline' | 'share' | 'manageCollections' | 'select' | 'delete'
