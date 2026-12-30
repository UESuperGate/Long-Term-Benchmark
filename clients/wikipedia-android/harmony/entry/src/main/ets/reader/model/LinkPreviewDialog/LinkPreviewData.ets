export interface LinkPreviewData {
  title: string
  pageUri: string
  extractHtml: string
  thumbnailUrl?: string
  galleryUrls?: string[]
  distance?: string
  fromPlaces?: boolean
  isWatched?: boolean
  isInReadingList?: boolean
  isDisambiguation?: boolean
  isTalkPage?: boolean
  isUserPage?: boolean
  isStubArticle?: boolean
  hasLocation?: boolean
}

export type LinkPreviewState = 'loading' | 'content' | 'error' | 'offline' | 'missing' | 'userMissing'
