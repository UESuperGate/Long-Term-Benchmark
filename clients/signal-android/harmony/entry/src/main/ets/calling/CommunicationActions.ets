import { AppDependencies } from '../account/AppDependencies';
import { ActiveCallData } from './ActiveCallRegistry';

export type CallConflictHandler = () => void;

export interface CommunicationRecipient {
  id: string;
  registered: boolean;
  e164?: string;
}

export class CommunicationActions {
  static async startVoiceCall(
    recipient: CommunicationRecipient,
    onConflict: CallConflictHandler,
  ): Promise<'started' | 'conflict' | 'unregistered'> {
    if (!recipient.registered) {
      return 'unregistered';
    }
    const registry = AppDependencies.getActiveCallRegistry();
    if (registry.isCallActive()) {
      const active = registry.getActiveCall();
      if (active !== undefined && active.recipientId === recipient.id) {
        return 'started';
      }
      onConflict();
      return 'conflict';
    }
    registry.setActiveCall({ recipientId: recipient.id, isVideo: false });
    return 'started';
  }

  static async startVideoCall(
    recipient: CommunicationRecipient,
    onConflict: CallConflictHandler,
  ): Promise<'started' | 'conflict'> {
    const registry = AppDependencies.getActiveCallRegistry();
    if (registry.isCallActive()) {
      const active = registry.getActiveCall();
      if (active !== undefined && active.recipientId === recipient.id) {
        return 'started';
      }
      onConflict();
      return 'conflict';
    }
    registry.setActiveCall({ recipientId: recipient.id, isVideo: true });
    return 'started';
  }

  static openBrowserLink(url: string): void {
    console.info(`[CommunicationActions] openBrowserLink ${url}`);
  }

  static matchesActiveRecipient(active: ActiveCallData | undefined, recipientId: string): boolean {
    return active !== undefined && active.recipientId === recipientId;
  }
}