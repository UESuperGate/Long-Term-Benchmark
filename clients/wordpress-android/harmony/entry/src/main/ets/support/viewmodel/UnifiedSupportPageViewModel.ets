import { AccountSessionStore } from '../../persistence/AccountSessionStore';
import { isNetworkAvailable } from '../../connectivity/WpNetworkAvailability';
import { UnifiedSupportRepository } from '../repository/UnifiedSupportRepository';

export interface UnifiedSupportConversation {
  id: number;
  title: string;
  description: string;
  status: string;
  isBot: boolean;
  updatedLabel: string;
  canAcceptReply?: boolean;
}

const REFRESH_INTERVAL_MS: number = 60_000;

@ObservedV2
export class UnifiedSupportPageViewModel {
  @Trace conversations: UnifiedSupportConversation[] = [];
  @Trace state: string = 'loading';
  private refreshTimer: number = -1;
  private silentRefreshInFlight: boolean = false;
  private explicitLoadInFlight: boolean = false;

  async init(): Promise<void> {
    await AccountSessionStore.hydrate();
    if (!AccountSessionStore.isSignedIn()) {
      this.state = 'forbidden';
      return;
    }
    await this.loadVisible();
    this.startForegroundRefresh();
  }

  dispose(): void {
    if (this.refreshTimer >= 0) {
      clearInterval(this.refreshTimer);
      this.refreshTimer = -1;
    }
  }

  startForegroundRefresh(): void {
    if (this.refreshTimer >= 0) {
      return;
    }
    this.refreshTimer = setInterval(() => {
      void this.refreshSilent();
    }, REFRESH_INTERVAL_MS);
  }

  async onForeground(): Promise<void> {
    await this.refreshSilent();
  }

  async loadVisible(): Promise<void> {
    if (!isNetworkAvailable()) {
      this.state = this.conversations.length > 0 ? 'loaded' : 'offline';
      return;
    }
    if (!AccountSessionStore.isSignedIn()) {
      this.state = 'forbidden';
      return;
    }
    this.explicitLoadInFlight = true;
    if (this.conversations.length === 0) {
      this.state = 'loading';
    }
    const result = await UnifiedSupportRepository.loadConversationSummaries();
    this.explicitLoadInFlight = false;
    if (result === undefined) {
      this.state = this.conversations.length > 0 ? 'loaded' : 'error';
      return;
    }
    this.conversations = result;
    this.state = 'loaded';
  }

  async refreshSilent(): Promise<void> {
    if (this.silentRefreshInFlight || this.explicitLoadInFlight) {
      return;
    }
    if (!isNetworkAvailable() || !AccountSessionStore.isSignedIn()) {
      return;
    }
    this.silentRefreshInFlight = true;
    const result = await UnifiedSupportRepository.loadConversationSummaries();
    this.silentRefreshInFlight = false;
    if (result !== undefined) {
      this.conversations = result;
      this.state = 'loaded';
    }
  }

  prependConversation(item: UnifiedSupportConversation): void {
    this.conversations = [item, ...this.conversations];
  }
}