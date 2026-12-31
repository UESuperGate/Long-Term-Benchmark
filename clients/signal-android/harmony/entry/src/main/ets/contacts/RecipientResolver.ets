import { AppDependencies } from '../account/AppDependencies';

export interface ResolvedRecipient {
  id: string;
  displayName: string;
}

export class RecipientResolver {
  static resolve(recipientId: string, fallbackName?: string): ResolvedRecipient {
    if (recipientId.length === 0) {
      return { id: '', displayName: fallbackName ?? '' };
    }
    const cached = AppDependencies.getRecipientCache().get(recipientId);
    if (cached !== undefined) {
      return { id: recipientId, displayName: cached.displayName };
    }
    if (fallbackName !== undefined && fallbackName.length > 0) {
      return { id: recipientId, displayName: fallbackName };
    }
    return { id: recipientId, displayName: recipientId };
  }
}