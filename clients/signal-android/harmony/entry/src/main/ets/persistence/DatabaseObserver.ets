export type DatabaseObserverCallback = () => void;

type ObserverCallback = () => void;

export class DatabaseObserver {
  private readonly attachmentListeners: Set<ObserverCallback> = new Set();
  private readonly recipientListeners: Set<ObserverCallback> = new Set();

  addRecipientListener(listener: ObserverCallback): () => void {
    this.recipientListeners.add(listener);
    return () => this.recipientListeners.delete(listener);
  }

  notifyRecipientChanged(): void {
    this.recipientListeners.forEach((listener) => listener());
  }

  addAttachmentListener(listener: ObserverCallback): void {
    this.attachmentListeners.add(listener);
  }

  removeAttachmentListener(listener: ObserverCallback): void {
    this.attachmentListeners.delete(listener);
  }

  notifyAttachmentChanged(): void {
    this.attachmentListeners.forEach((listener) => listener());
  }
  private readonly conversationListeners: Set<DatabaseObserverCallback> = new Set();

  onConversationListChanged(callback: DatabaseObserverCallback): void {
    this.conversationListeners.add(callback);
  }

  notifyConversationListChanged(): void {
    for (const listener of this.conversationListeners) {
      listener();
    }
  }
}