export interface GalleryMedia {
  title: string
  thumbUrl: ResourceStr
  originalUrl?: string
  mime?: string
  videoUrl?: string
  localizedSvg?: string
  description?: string
  captions?: Record<string, string>
  tagsCount?: number
  artist?: string
  credit?: string
  licenseName?: string
  licenseShortName?: string
  licenseUrl?: string
  protectedPage?: boolean
  commons?: boolean
  metadataMissing?: boolean
  mediaPage?: Object
}

export interface GalleryParams {
  title?: string
  wikiSite?: string
  filename?: string
  revision?: number
  items?: GalleryMedia[]
  imageUrl?: string
  transitionSrc?: string
  languageCode?: string
  languages?: string[]
  languageNames?: Record<string, string>
  loggedIn?: boolean
  errorType?: string
  downloadState?: string
  pagerIndex?: number
  controlsShowing?: boolean
}

export interface GalleryEditResult {
  intentExtraAction?: string
  action?: string
  caption?: string
  resultCode?: number
}
