import { SignalDatabase } from '../persistence/SignalDatabase';

export class AttachmentDownloadScheduler {
  static async downloadIfNeeded(attachmentId: number): Promise<void> {
    const row = await SignalDatabase.get().attachments.getAttachment(attachmentId);
    if (row === undefined) {
      return;
    }
    console.info(`[AttachmentDownloadScheduler] enqueue attachment ${attachmentId} for CDN download`);
  }
}