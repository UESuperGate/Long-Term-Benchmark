// Ported from org.thoughtcrime.securesms.{main, conversation, conversationlist, components, delete, longmessage, messagedetails, messagerequests, mms, sms, reactions, revealable, search}
// Source boundary: Signal Android v7.40.2 (556bcda58ae6).

export type ConversationFilterTab = 'ALL' | 'UNREAD' | 'PINNED' | 'GROUPS';

export interface ConversationThreadRecord {
  threadId: number;
  title: string;
  snippet: string;
  unreadCount: number;
  pinned: boolean;
  archived: boolean;
  isGroup: boolean;
  lastTimestampMs: number;
}

export function filterConversations(
  items: ConversationThreadRecord[],
  tab: ConversationFilterTab,
  query: string = '',
  includeArchived: boolean = false
): ConversationThreadRecord[] {
  const q = query.trim().toLowerCase();
  return items
    .filter((item: ConversationThreadRecord) => includeArchived || !item.archived)
    .filter((item: ConversationThreadRecord) => {
      if (tab === 'UNREAD') return item.unreadCount > 0;
      if (tab === 'PINNED') return item.pinned;
      if (tab === 'GROUPS') return item.isGroup;
      return true;
    })
    .filter((item: ConversationThreadRecord) =>
      !q || (item.title + ' ' + item.snippet).toLowerCase().includes(q)
    )
    .sort((a: ConversationThreadRecord, b: ConversationThreadRecord) => {
      if (a.pinned !== b.pinned) return a.pinned ? -1 : 1;
      return b.lastTimestampMs - a.lastTimestampMs;
    });
}

export const THREE_HOURS_MS: number = 3 * 60 * 60 * 1000;

export function canRemoteDeleteForEveryone(sentAtMs: number, nowMs: number = Date.now(), isOutgoing: boolean = true): boolean {
  if (!isOutgoing || sentAtMs <= 0) {
    return false;
  }
  return nowMs - sentAtMs <= THREE_HOURS_MS;
}

export function toggleMessageReaction(reactions: string[], emoji: string): string[] {
  const clean = emoji.trim();
  if (!clean) return reactions.slice();
  if (reactions.includes(clean)) {
    return reactions.filter((r: string) => r !== clean);
  }
  return reactions.concat([clean]);
}

export function isLongMessageBody(text: string, thresholdChars: number = 2000): boolean {
  return text.length > thresholdChars;
}
