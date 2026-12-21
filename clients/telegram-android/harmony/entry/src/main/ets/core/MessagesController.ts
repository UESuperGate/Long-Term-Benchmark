import { AccountInstance } from './AccountInstance';

export interface BatchTargetOutcome {
  targetId: string;
  ok: boolean;
  error: string;
}

export class MessagesController {
  private readonly account: AccountInstance;
  activeChatId: string = '';
  activeTopicId: number = 0;
  backstack: string[] = ['dialogs'];
  usernameCache: Map<string, string> = new Map<string, string>();
  privateSeenExactTimeAllowed: boolean = true;

  constructor(account: AccountInstance) {
    this.account = account;
  }

  switchChat(chatId: string, topicId: number = 0): number {
    this.activeChatId = chatId;
    this.activeTopicId = topicId;
    return this.account.connections.bumpEpoch();
  }

  pushRoute(route: string): void {
    if (this.backstack.length === 0 || this.backstack[this.backstack.length - 1] !== route) {
      this.backstack.push(route);
    }
  }

  popRoute(): string {
    if (this.backstack.length > 1) {
      this.backstack.pop();
    }
    return this.backstack.length > 0 ? this.backstack[this.backstack.length - 1] : 'dialogs';
  }

  resolveUsername(username: string, resolvedPeer: string | null): string | null {
    if (resolvedPeer === null) {
      return null;
    }
    this.usernameCache.set(username, resolvedPeer);
    return resolvedPeer;
  }

  filterFailedTargets(outcomes: BatchTargetOutcome[]): string[] {
    const failed: string[] = [];
    for (let i = 0; i < outcomes.length; i++) {
      if (!outcomes[i].ok) {
        failed.push(outcomes[i].targetId);
      }
    }
    return failed;
  }
}
