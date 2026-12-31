import { ContactSearchRepository } from '../contacts/ContactSearchRepository';
import { SignalDatabase } from '../persistence/SignalDatabase';

export interface CallInfoRow {
  label: string;
  messageId: number;
}

export class CallInfoRepository {
  static async load(callMessageIds: number[], peerId?: string): Promise<{ displayName: string; rows: CallInfoRow[] }> {
    let displayName = 'Unknown';
    if (peerId !== undefined) {
      const recipient = ContactSearchRepository.resolveRecipient(peerId);
      if (recipient !== undefined) {
        displayName = recipient.displayName;
      }
    }
    const rows: CallInfoRow[] = [];
    if (callMessageIds.length > 0) {
      for (const id of callMessageIds) {
        rows.push({ label: `Call record #${id}`, messageId: id });
      }
    } else {
      rows.push({ label: 'Incoming voice call', messageId: -1 });
      rows.push({ label: 'Outgoing video call', messageId: -2 });
    }
    try {
      SignalDatabase.get();
    } catch (_err) {
    }
    return { displayName, rows };
  }
}