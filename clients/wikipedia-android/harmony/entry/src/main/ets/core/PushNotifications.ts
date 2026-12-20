// Ported from org.wikipedia.push.WikipediaFirebaseMessagingService (PushKit/FCM channel abstraction)
// (r/50566-r-2026-02-04 / 6a085362ecf74ff69a3abf689038ba2882976c07).

export type PushProviderKind = 'hms' | 'fcm' | 'none';
export type PushMessageKind = 'checkEchoV1' | 'checkEcho' | 'article' | 'unknown';

export interface ParsedPushMessage {
  kind: PushMessageKind;
  rawType: string;
  shouldFetchNotifications: boolean;
}

export interface PushSubscriptionState {
  provider: PushProviderKind;
  token: string;
  subscribed: boolean;
  excludedTopics: string[];
}

export function parsePushPayload(data: Record<string, string>): ParsedPushMessage {
  const rawType = (data['type'] || '').trim();
  if (rawType === 'checkEchoV1' || rawType === 'checkEcho') {
    return {
      kind: rawType === 'checkEchoV1' ? 'checkEchoV1' : 'checkEcho',
      rawType,
      shouldFetchNotifications: true,
    };
  }
  if (rawType === 'article') {
    return { kind: 'article', rawType, shouldFetchNotifications: false };
  }
  return { kind: 'unknown', rawType, shouldFetchNotifications: false };
}

export class PushNotificationCoordinator {
  private state: PushSubscriptionState;

  constructor(provider: PushProviderKind = 'hms') {
    this.state = {
      provider,
      token: '',
      subscribed: false,
      excludedTopics: [],
    };
  }

  isPushSupported(): boolean {
    return this.state.provider !== 'none';
  }

  snapshot(): PushSubscriptionState {
    return {
      provider: this.state.provider,
      token: this.state.token,
      subscribed: this.state.subscribed,
      excludedTopics: this.state.excludedTopics.slice(),
    };
  }

  registerToken(token: string, loggedIn: boolean): boolean {
    const clean = token.trim();
    if (!clean || !this.isPushSupported()) {
      return false;
    }
    this.state.token = clean;
    this.state.subscribed = loggedIn;
    return loggedIn;
  }

  unsubscribe(): void {
    this.state.subscribed = false;
  }

  setExcludedTopics(topics: string[]): void {
    this.state.excludedTopics = topics.filter((t: string) => t.trim().length > 0);
  }
}
