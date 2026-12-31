export interface CachedRecipient {
  id: string;
  displayName: string;
  registered: boolean;
}

export class RecipientCache {
  private readonly map: Map<string, CachedRecipient> = new Map();

  get(recipientId: string): CachedRecipient | undefined {
    return this.map.get(recipientId);
  }

  put(recipient: CachedRecipient): void {
    this.map.set(recipient.id, recipient);
  }

  invalidate(recipientId: string): void {
    this.map.delete(recipientId);
  }
}