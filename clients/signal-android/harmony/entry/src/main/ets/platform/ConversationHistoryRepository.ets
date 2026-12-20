import { HistoryMessage, HistoryPreference, historyDeliveryStatus } from '../core/ConversationHistory';
import { ReceivedText, SentSignalMessage, SignalConversationPreference, SignalSessionState, SignalSessionStore } from './SignalSessionStore';
import { SignalAttachmentPointer } from './SignalAttachment';

export interface ConversationHistorySnapshot {
  messages: HistoryMessage[];
  preferences: HistoryPreference[];
  attachments: Record<string, SignalAttachmentPointer[]>;
}

export class ConversationHistoryRepository {
  private aci: SignalSessionStore;
  private pni: SignalSessionStore;

  constructor(directory: string, account: string) {
    this.aci = new SignalSessionStore(directory, account, 'aci');
    this.pni = new SignalSessionStore(directory, account, 'pni');
  }

  async read(): Promise<ConversationHistorySnapshot> {
    const aci = await this.aci.read();
    const pni = await this.pni.read();
    const messages: HistoryMessage[] = [];
    const attachments: Record<string, SignalAttachmentPointer[]> = {};
    const appendIncoming = (message: ReceivedText, namespace: string): void => {
      const id = 'in:' + namespace + ':' + message.id;
      attachments[id] = message.attachments ?? [];
      messages.push({ id, destination: message.sender, text: message.text,
        timestamp: message.timestamp, outgoing: false, pending: false,
        attachmentNames: message.attachments?.map(pointer => pointer.name) ?? [] });
    };
    aci.messages.forEach(message => appendIncoming(message, 'aci'));
    pni.messages.forEach(message => appendIncoming(message, 'pni'));
    (aci.sentMessages ?? []).forEach((message: SentSignalMessage) => {
      const id = 'out:' + message.destination + ':' + String(message.timestamp);
      attachments[id] = message.attachments ?? [];
      messages.push({ id,
        destination: message.destination, text: message.text, timestamp: message.timestamp,
        outgoing: true, pending: message.status === 'pending',
        deliveryStatus: historyDeliveryStatus(message.destination, message.timestamp, message.status === 'pending', aci.events),
        attachmentNames: message.attachments?.map(pointer => pointer.name) ?? [] });
    });
    return { messages: messages.sort((a, b) => a.timestamp - b.timestamp || a.id.localeCompare(b.id)),
      preferences: aci.conversationPreferences ?? [], attachments };
  }

  async preference(destination: string, title: string, pinned: boolean, archived: boolean, readThrough: number): Promise<void> {
    if (!/^(PNI:)?[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i.test(destination) ||
        title.length > 256 || !Number.isSafeInteger(readThrough) || readThrough < 0) throw new Error('Invalid conversation settings');
    await this.aci.update(async (state: SignalSessionState) => {
      state.conversationPreferences = state.conversationPreferences ?? [];
      const previous = state.conversationPreferences.find(row => row.destination === destination);
      const preference: SignalConversationPreference = { destination, title, pinned, archived,
        readThrough: Math.max(previous?.readThrough ?? 0, readThrough) };
      if (previous) state.conversationPreferences.splice(state.conversationPreferences.indexOf(previous), 1, preference);
      else state.conversationPreferences.push(preference);
    });
  }
}
