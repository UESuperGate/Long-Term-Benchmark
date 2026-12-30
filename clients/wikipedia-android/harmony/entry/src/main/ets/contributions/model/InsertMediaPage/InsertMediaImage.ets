export interface InsertMediaImage {
  title: string
  description: string
  thumbnail?: string
}

export interface InsertMediaResult {
  extraImageTitle: string
  resultImageCaption: string
  resultImageAlt: string
  resultImageType: string
  resultImagePos: string
  resultImageSize: string
}
