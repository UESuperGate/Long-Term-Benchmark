export interface MediaViewerItem {
  eventId?: string
  uri?: string
  thumbnail?: string
  kind?: string
  name?: string
  senderName?: string
  dateSent?: string
  caption?: string
  validation?: 'loading' | 'valid' | 'invalid'
  loadState?: 'loading' | 'success' | 'failure'
}

export interface MediaViewerPageParams extends MediaViewerItem {
  items?: MediaViewerItem[]
  currentIndex?: number
  canShowInfo?: boolean
  state?: 'loading' | 'success' | 'failure'
}
