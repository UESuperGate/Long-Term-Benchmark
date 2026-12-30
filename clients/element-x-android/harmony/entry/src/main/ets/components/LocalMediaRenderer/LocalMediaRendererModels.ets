export interface LocalMedia {
  uri: Object
  info: MediaInfo
}

export interface MediaInfo {
  filename: string
  caption?: string
  formattedCaption?: Object
  mimeType: string
  fileSize?: number
  formattedFileSize: string
  fileExtension: string
  senderId?: string
  senderName?: string
  senderAvatar?: string
  dateSent?: string
  dateSentFull?: string
  waveform?: number[]
  duration?: string
}
