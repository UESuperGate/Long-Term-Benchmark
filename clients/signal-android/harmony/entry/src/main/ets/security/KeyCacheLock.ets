export class KeyCacheLock {
  private static locked: boolean = true;

  static isLocked(): boolean {
    return KeyCacheLock.locked;
  }

  static setLocked(locked: boolean): void {
    KeyCacheLock.locked = locked;
  }

  static onMasterSecretCleared(): void {
    KeyCacheLock.locked = true;
  }
}