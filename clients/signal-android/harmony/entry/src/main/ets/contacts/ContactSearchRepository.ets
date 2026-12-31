import { AppDependencies } from '../account/AppDependencies';
import { CachedRecipient, RecipientCache } from './RecipientCache';

export interface ContactSearchItem {
  id: string;
  name: string;
  section: string;
  isStory: boolean;
  registered: boolean;
  pushOnly: boolean;
}

export enum ContactSearchError {
  HARD_LIMIT = 'hard_limit',
  NOT_SELECTABLE = 'not_selectable',
}

const SEED_CONTACTS: ContactSearchItem[] = [
  { id: 'self', name: 'Note to self', section: 'recents', isStory: false, registered: true, pushOnly: false },
  { id: 'recent-alice', name: 'Alice Chen', section: 'recents', isStory: false, registered: true, pushOnly: false },
  { id: 'group-dev', name: 'Dev Team', section: 'recents', isStory: false, registered: true, pushOnly: false },
  { id: 'alice', name: 'Alice', section: 'contacts', isStory: false, registered: true, pushOnly: false },
  { id: 'bob', name: 'Bob Martinez', section: 'contacts', isStory: false, registered: true, pushOnly: false },
  { id: 'carol', name: 'Carol Wu', section: 'contacts', isStory: true, registered: true, pushOnly: false },
  { id: 'story-alice', name: 'Alice (story)', section: 'recents', isStory: true, registered: true, pushOnly: true },
];

export class ContactSearchRepository {
  private static readonly cache: RecipientCache = AppDependencies.getRecipientCache();

  static seedIfEmpty(): void {
    for (const item of SEED_CONTACTS) {
      if (ContactSearchRepository.cache.get(item.id) === undefined) {
        ContactSearchRepository.cache.put({
          id: item.id,
          displayName: item.name,
          registered: item.registered,
        });
      }
    }
  }

  static listForShare(query: string): ContactSearchItem[] {
    ContactSearchRepository.seedIfEmpty();
    const q = query.trim().toLowerCase();
    return SEED_CONTACTS.filter((item) => !item.pushOnly || item.isStory)
      .filter((item) => q.length === 0 || item.name.toLowerCase().includes(q));
  }

  static listForGiftFlow(query: string, excludeSelf: boolean = true): ContactSearchItem[] {
    ContactSearchRepository.seedIfEmpty();
    const q = query.trim().toLowerCase();
    return SEED_CONTACTS
      .filter((item) => !excludeSelf || item.id !== 'self')
      .filter((item) => item.registered)
      .filter((item) => q.length === 0 || item.name.toLowerCase().includes(q));
  }

  static listForSingleSelection(query: string, blockedUserSelection: boolean): ContactSearchItem[] {
    ContactSearchRepository.seedIfEmpty();
    const q = query.trim().toLowerCase();
    return SEED_CONTACTS
      .filter((item) => blockedUserSelection || item.registered)
      .filter((item) => q.length === 0 || item.name.toLowerCase().includes(q));
  }

  static resolveRecipient(id: string): CachedRecipient | undefined {
    ContactSearchRepository.seedIfEmpty();
    return ContactSearchRepository.cache.get(id);
  }

  static assertSelectable(id: string): ContactSearchError | undefined {
    if (SEED_CONTACTS.length > 500) {
      return ContactSearchError.HARD_LIMIT;
    }
    if (id.startsWith('group-')) {
      return ContactSearchError.NOT_SELECTABLE;
    }
    const item = SEED_CONTACTS.find((c) => c.id === id);
    if (item !== undefined && !item.registered) {
      return ContactSearchError.NOT_SELECTABLE;
    }
    return undefined;
  }

  static giftFlowRecents(query: string): ContactSearchItem[] {
    const q = query.trim().toLowerCase();
    if (q.length > 0) {
      return [];
    }
    return SEED_CONTACTS.filter((item) => item.section === 'recents' && item.registered);
  }

  static giftFlowIndividuals(query: string, excludeSelf: boolean): ContactSearchItem[] {
    return ContactSearchRepository.listForGiftFlow(query, excludeSelf)
      .filter((item) => item.section === 'contacts' || item.pushOnly);
  }
}