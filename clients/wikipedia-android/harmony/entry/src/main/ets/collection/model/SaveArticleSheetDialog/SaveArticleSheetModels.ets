export interface SaveArticleUiModel {
  title: string
  description?: string
  thumbUrl?: string
  isSaved: boolean
}

export interface SaveCollectionUiModel {
  id: number
  title: string
  totalPages: number
  thumbUrl?: string
  containsArticle: boolean
}
