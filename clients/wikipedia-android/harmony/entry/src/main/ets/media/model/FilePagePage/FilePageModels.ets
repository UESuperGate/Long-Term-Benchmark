export interface FilePageParams {
  title?: string
  displayTitle?: string
  languageCode?: string
  wikiSite?: string
  allowEdit?: boolean
  fromCommons?: boolean
  isProtected?: boolean
  thumbUrl?: ResourceStr
  thumbWidth?: number
  thumbHeight?: number
  description?: string
  caption?: string
  tags?: string[]
  artist?: string
  date?: string
  credit?: string
  license?: string
  licenseUrl?: string
  fileUrl?: string
  mime?: string
  uploadTimestamp?: string
  uploader?: string
  error?: string
}

export interface FilePageDetail {
  title: ResourceStr
  text: string
  url?: string
  editable?: boolean
  kind?: string
  divider?: boolean
}
