// Presentation of real encrypted message records. No seeded conversation data.
export interface HistoryMessage {
  id: string;
  destination: string;
  text: string;
  timestamp: number;
  outgoing: boolean;
  pending: boolean;
  attachmentNames: string[];
  deliveryStatus?: 'Sending…' | 'Sent' | 'Delivered' | 'Read';
}

export interface HistoryReceipt {
  sender: string;
  kind: string;
  action: number;
  timestamps: number[];
}

// ConversationItemFooter v7.40.2 and V2ConversationItemTextOnlyViewHolder
// v8.30.0: pending takes precedence, then read receipt, delivery, sent.
// VIEWED (2) belongs to media state and is not a read receipt for this footer.
export function historyDeliveryStatus(destination: string, timestamp: number,
  pending: boolean, events: HistoryReceipt[]): 'Sending…' | 'Sent' | 'Delivered' | 'Read' {
  if (pending) return 'Sending…';
  const receipts = events.filter(event => event.kind === 'receipt' && event.sender === destination &&
    Number.isSafeInteger(timestamp) && timestamp > 0 && event.timestamps.includes(timestamp));
  if (receipts.some(event => event.action === 1)) return 'Read';
  if (receipts.some(event => event.action === 0)) return 'Delivered';
  return 'Sent';
}

export interface HistoryPreference {
  destination: string;
  title: string;
  pinned: boolean;
  archived: boolean;
  readThrough: number;
}

export interface HistoryThread {
  destination: string;
  title: string;
  snippet: string;
  timestamp: number;
  unread: number;
  pinned: boolean;
  archived: boolean;
}

export function historyThreads(messages: HistoryMessage[], preferences: HistoryPreference[],
  query: string = '', archived: boolean = false): HistoryThread[] {
  const result: HistoryThread[] = [];
  const q = query.trim().toLocaleLowerCase();
  for (const message of messages.slice().sort((a, b) => a.timestamp - b.timestamp || a.id.localeCompare(b.id))) {
    let thread = result.find(row => row.destination === message.destination);
    if (!thread) {
      const preference = preferences.find(row => row.destination === message.destination);
      thread = { destination: message.destination, title: preference?.title || message.destination,
        snippet: '', timestamp: 0, unread: 0, pinned: preference?.pinned ?? false, archived: preference?.archived ?? false };
      result.push(thread);
    }
    const preference = preferences.find(row => row.destination === message.destination);
    if (!message.outgoing && message.timestamp > (preference?.readThrough ?? 0)) thread.unread++;
    thread.timestamp = message.timestamp;
    thread.snippet = message.text || message.attachmentNames.join(', ');
  }
  return result.filter(thread => thread.archived === archived && (!q ||
    thread.title.toLocaleLowerCase().includes(q) || messages.some(message => message.destination === thread.destination &&
      (message.text + ' ' + message.attachmentNames.join(' ')).toLocaleLowerCase().includes(q))))
    .sort((a, b) => Number(b.pinned) - Number(a.pinned) || b.timestamp - a.timestamp || a.destination.localeCompare(b.destination));
}
