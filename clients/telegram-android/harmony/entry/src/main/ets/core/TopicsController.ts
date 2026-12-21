import { AccountInstance } from './AccountInstance';
import { MessagesController } from './MessagesController';

export interface ForumTopicRecord {
  topicId: number;
  title: string;
  pinned: boolean;
  closed: boolean;
  unreadCount: number;
}

export class TopicsController {
  private readonly account: AccountInstance;
  private readonly messages: MessagesController;
  topics: ForumTopicRecord[] = [];
  topicsState: string = 'idle';
  topicsError: string = '';
  canManageTopics: boolean = true;

  constructor(account: AccountInstance, messages: MessagesController) {
    this.account = account;
    this.messages = messages;
    const raw = this.account.storage.getJson('topics', 'list');
    if (raw !== null) {
      this.topics = JSON.parse(raw) as ForumTopicRecord[];
      this.topicsState = this.topics.length === 0 ? 'empty' : 'populated';
    }
  }

  loadTopics(serverTopics: ForumTopicRecord[], shouldFail: boolean = false): boolean {
    const epoch = this.account.connections.currentEpoch();
    if (!this.account.connections.tryBeginInflight('topics_load')) {
      return false;
    }
    this.topicsState = 'loading';
    this.topicsError = '';
    try {
      if (!this.account.connections.isEpochCurrent(epoch)) {
        return false;
      }
      if (shouldFail) {
        this.topicsState = 'error';
        this.topicsError = 'Failed to fetch forum topics';
        return false;
      }
      this.topics = serverTopics.slice();
      this.topicsState = this.topics.length === 0 ? 'empty' : 'populated';
      this.persist();
      return true;
    } finally {
      this.account.connections.endInflight('topics_load');
    }
  }

  paginateTopics(nextPage: ForumTopicRecord[]): number {
    const seen = new Set<number>();
    for (let i = 0; i < this.topics.length; i++) {
      seen.add(this.topics[i].topicId);
    }
    let added = 0;
    for (let i = 0; i < nextPage.length; i++) {
      if (!seen.has(nextPage[i].topicId)) {
        seen.add(nextPage[i].topicId);
        this.topics.push(nextPage[i]);
        added += 1;
      }
    }
    if (this.topics.length > 0) {
      this.topicsState = 'populated';
    }
    this.persist();
    return added;
  }

  routeToTopic(chatId: string, topicId: number): boolean {
    if (topicId <= 0) {
      return false;
    }
    this.messages.switchChat(chatId, topicId);
    return true;
  }

  toggleTopicClosed(topicId: number, shouldFail: boolean = false): boolean {
    if (!this.canManageTopics) {
      return false;
    }
    for (let i = 0; i < this.topics.length; i++) {
      if (this.topics[i].topicId === topicId) {
        if (shouldFail) {
          this.topicsError = 'RPC error updating topic';
          return false;
        }
        this.topics[i].closed = !this.topics[i].closed;
        this.persist();
        return true;
      }
    }
    return false;
  }

  createTopic(title: string, commit: boolean): boolean {
    if (!commit || title.trim().length === 0) {
      return false;
    }
    const nextId = this.topics.length + 100;
    this.topics.push({ topicId: nextId, title: title.trim(), pinned: false, closed: false, unreadCount: 0 });
    this.topicsState = 'populated';
    this.persist();
    return true;
  }

  private persist(): void {
    this.account.storage.putJson('topics', 'list', JSON.stringify(this.topics));
  }
}
