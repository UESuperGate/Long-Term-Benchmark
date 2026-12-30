export interface TagDescription {
  value?: string
}

export interface TagMetadata {
  ImageDescription?: TagDescription
}

export interface TagImageInfo {
  thumburl?: string
  url?: string
  mime?: string
  extmetadata?: TagMetadata
}

export interface TagPage {
  pageid?: number
  entityterms?: TagEntityTerms
  title?: string
  imageinfo?: TagImageInfo[]
  videoinfo?: TagImageInfo[]
  thumbUrl?: string
  caption?: string
  revisions?: TagRevision[]
}

export interface TagEntityTerms { label?: string[] }

export interface TagRevision { slots?: TagSlots }
export interface TagSlots { mediainfo?: TagContent }
export interface TagContent { content?: string }

export interface TagEditParams {
  imageTagPage?: string | TagPage
  invokeSource?: string
  loadError?: string
  publishError?: boolean
}

export interface TagResult {
  intentExtraAction: string
}

export interface TagFileParams {
  title: string
  allowEdit: boolean
}

export class ImageTag {
  wikidataId: string
  label: string
  description: string
  selected: boolean

  constructor(id: string, label: string, description: string, selected: boolean = false) {
    this.wikidataId = id
    this.label = label
    this.description = description
    this.selected = selected
  }
}
