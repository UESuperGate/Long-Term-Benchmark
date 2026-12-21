export class TelegramDeviceSensors {
  private activeCount: number = 0;

  acquire(): number {
    this.activeCount += 1;
    return this.activeCount;
  }

  releaseAll(): void {
    this.activeCount = 0;
  }

  activeListeners(): number {
    return this.activeCount;
  }
}
