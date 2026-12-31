export enum FeedbackFormAttachmentKind {
  IMAGE = 'image',
  VIDEO = 'video'
}

export interface FeedbackFormAttachment {
  uri: string;
  size: number;
  mimeType: string;
  kind: FeedbackFormAttachmentKind;
}

export const FEEDBACK_FORM_MAX_ATTACHMENTS: number = 5;
export const FEEDBACK_FORM_MAX_ATTACHMENT_BYTES: number = 32_000_000;

export function feedbackFormSupportsMime(mimeType: string): boolean {
  if (mimeType.length === 0) {
    return false;
  }
  const lower = mimeType.toLowerCase();
  return lower.startsWith('image') || lower.startsWith('video');
}