export interface GalleryMediaItem {
  id: string
  eventId?: string
  kind: string
  uri?: string
  name?: string
  subtitle?: string
  date?: string
  validation?: string
  thumbnail?: string
}

export interface MediaGalleryPageParams {
  roomId?: string
  roomName?: string
  state?: string
  imageAndVideoItems?: GalleryMediaItem[]
  fileItems?: GalleryMediaItem[]
}
