import { LocalMedia } from '../../../components/LocalMediaView/LocalMediaViewModels'

export interface PreviewAttachment {
  localMedia: LocalMedia
  sendAsFile?: boolean
}

export interface VideoPresetEstimate {
  preset: string
  subtitle: string
  formattedSize: string
  canUpload: boolean
}

export interface AttachmentsPreviewParams {
  attachments?: PreviewAttachment[]
  currentIndex?: number
  caption?: string
  maxUploadSizeText?: string
  maxUploadSize?: number
  videoPresets?: VideoPresetEstimate[]
  sendMedia?: (attachments: PreviewAttachment[], caption: string, optimized: boolean, videoPreset: string) => Promise<void>
  exportImage?: (attachment: PreviewAttachment, rotation: number, flipX: boolean,
    flipY: boolean) => Promise<PreviewAttachment>
}
