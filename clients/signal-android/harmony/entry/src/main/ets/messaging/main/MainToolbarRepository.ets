import { SignalDatabase } from '../../persistence/SignalDatabase';
import { DatabaseObserver } from '../../persistence/DatabaseObserver';

export class MainToolbarRepository {
  private static observer: DatabaseObserver | undefined;

  static setObserver(observer: DatabaseObserver): void {
    MainToolbarRepository.observer = observer;
  }

  static async markAllChatsRead(): Promise<void> {
    await SignalDatabase.get().threads.markAllThreadsRead();
    MainToolbarRepository.observer?.notifyConversationListChanged();
  }
}