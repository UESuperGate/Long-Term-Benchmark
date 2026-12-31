import { SignalDatabase } from '../persistence/SignalDatabase';
import { SignalStore } from '../preferences/SignalStore';

export class TurnOffContactJoinedActions {
  static async confirmTurnOff(threadId: number): Promise<void> {
    const db = SignalDatabase.get();
    await db.threads.setRead(threadId);
    SignalStore.get().settings.setNotifyWhenContactJoinsSignal(false);
  }
}