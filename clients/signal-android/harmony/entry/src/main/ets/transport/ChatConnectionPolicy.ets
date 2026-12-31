import { SignalStore } from '../preferences/SignalStore';

export class ChatConnectionPolicy {
  static canOpenAuthenticatedChat(): boolean {
    const store = SignalStore.get();
    if (!store.account.isRegistered) {
      return false;
    }
    if (store.misc.isClientDeprecated) {
      return false;
    }
    if (store.account.isUnauthorizedReceived) {
      return false;
    }
    if (store.misc.isOldDeviceTransferLocked()) {
      return false;
    }
    return true;
  }
}