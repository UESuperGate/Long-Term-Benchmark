import { SignalStore } from '../preferences/SignalStore';

export interface AttachmentSaveRequest {
  attachmentId: number;
  conversationLabel: string;
}

export type AttachmentSaveCallback = (accepted: boolean) => void;

export class AttachmentSaver {
  static shouldShowStorageWarning(): boolean {
    return !SignalStore.get().uiHints.hasDismissedSaveStorageWarning();
  }

  static markStorageWarningDismissed(): void {
    SignalStore.get().uiHints.markDismissedSaveStorageWarning();
  }

  static async saveToDevice(
    request: AttachmentSaveRequest,
    onComplete: AttachmentSaveCallback,
  ): Promise<void> {
    if (AttachmentSaver.shouldShowStorageWarning()) {
      onComplete(false);
      return;
    }
    console.info(`[AttachmentSaver] saving attachment ${request.attachmentId} for ${request.conversationLabel}`);
    onComplete(true);
  }
}