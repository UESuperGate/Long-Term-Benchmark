import { SignalDatabase } from '../../persistence/SignalDatabase';
import { DatabaseObserver } from '../../persistence/DatabaseObserver';

export interface MainNavigationBadgeState {
  chatsCount: number;
  callsCount: number;
  storiesCount: number;
  storyFailure: boolean;
}

export class MainNavigationRepository {
  private static observer: DatabaseObserver | undefined;

  static setObserver(observer: DatabaseObserver): void {
    MainNavigationRepository.observer = observer;
  }

  static async loadBadgeState(): Promise<MainNavigationBadgeState> {
    const db = SignalDatabase.get();
    const chatsCount = await db.threads.getUnreadMessageCount();
    const callsCount = await db.calls.getUnreadMissedCallCount();
    const storiesCount = await db.threads.getUnreadStoryThreadCount();
    const storyFailure = await db.messages.hasFailedOutgoingStory();
    return { chatsCount, callsCount, storiesCount, storyFailure };
  }

  static subscribeBadges(onUpdate: (state: MainNavigationBadgeState) => void): () => void {
    const refresh = (): void => {
      void MainNavigationRepository.loadBadgeState().then(onUpdate);
    };
    refresh();
    if (MainNavigationRepository.observer !== undefined) {
      MainNavigationRepository.observer.onConversationListChanged(refresh);
    }
    return refresh;
  }
}