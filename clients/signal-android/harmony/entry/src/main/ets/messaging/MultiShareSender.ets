import { MessageSender, OutgoingMessageTarget } from './MessageSender';
import { ContactSearchRepository } from '../contacts/ContactSearchRepository';

export interface MultiSharePayload {
  text?: string;
  mediaUris?: string[];
  mimeType?: string;
}

export interface MultiShareResult {
  successCount: number;
  failureCount: number;
  storyCount: number;
}

export class MultiShareSender {
  static async send(recipientIds: string[], payload: MultiSharePayload): Promise<MultiShareResult> {
    let successCount = 0;
    let failureCount = 0;
    let storyCount = 0;
    for (const id of recipientIds) {
      const recipient = ContactSearchRepository.resolveRecipient(id);
      if (recipient === undefined) {
        failureCount++;
        continue;
      }
      const body = payload.text ?? (payload.mediaUris && payload.mediaUris.length > 0 ? '[media]' : '');
      try {
        await MessageSender.insertOutgoing({
          threadId: MultiShareSender.threadIdForRecipient(id),
          body,
          target: OutgoingMessageTarget.INDIVIDUAL,
        });
        successCount++;
        if (id.includes('story')) {
          storyCount++;
        }
      } catch (_err) {
        failureCount++;
      }
    }
    return { successCount, failureCount, storyCount };
  }

  private static threadIdForRecipient(recipientId: string): number {
    let hash = 0;
    for (let i = 0; i < recipientId.length; i++) {
      hash = (hash * 31 + recipientId.charCodeAt(i)) | 0;
    }
    return Math.abs(hash % 100000) + 1;
  }
}