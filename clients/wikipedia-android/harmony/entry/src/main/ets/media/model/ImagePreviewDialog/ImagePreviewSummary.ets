export interface ImagePreviewSummary {
  title: string
  displayTitle: string
  lang: string
  localizedLanguageName?: string
  description?: string
  pageDescription?: string
  thumbnailUrl?: string
  thumbnailWidth?: number
  thumbnailHeight?: number
  imageTags?: string
  artist?: string
  dateTime?: string
  credit?: string
  licenseName?: string
  licenseUrl?: string
  filePageUrl?: string
  imageFromCommons?: boolean
}

export interface ImagePreviewDetail {
  kind: string
  title: Resource
  text: string
  url?: string
  noDivider?: boolean
}
