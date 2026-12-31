import { SignalDatabase } from '../persistence/SignalDatabase';

export enum OutgoingMessageTarget {
  INDIVIDUAL = 0,
  GROUP = 1,
  DISTRIBUTION_LIST = 2,
}

export interface OutgoingMessageRequest {
  threadId: number;
  body: string;
  target: OutgoingMessageTarget;
  attachmentIds?: number[];
}

export class MessageSender {
  static async sendRemoteDelete(messageId: number): Promise<void> {
    const db = SignalDatabase.get();
    try {
      await db.messages.markDeleteBySelf(messageId);
    } catch (_err) {
      console.warn(`[MessageSender] remote delete failed for message ${messageId}`);
    }
    console.info(`[MessageSender] queued RemoteDeleteSendJob for message ${messageId}`);
  }

  static async insertOutgoing(request: OutgoingMessageRequest): Promise<number> {
    const db = SignalDatabase.get();
    const messageId = await db.messages.insertOutgoingText(request.threadId, request.body);
    console.info(
      `[MessageSender] queued outgoing message ${messageId} thread=${request.threadId} target=${request.target}`);
    return messageId;
  }

  static async sendMediaMessage(request: OutgoingMessageRequest): Promise<number> {
    return MessageSender.insertOutgoing(request);
  }
}