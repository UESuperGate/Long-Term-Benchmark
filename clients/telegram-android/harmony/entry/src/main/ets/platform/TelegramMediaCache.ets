export class TelegramMediaCache {
  private readonly cacheDir: string;

  constructor(cacheDir: string) {
    this.cacheDir = cacheDir;
  }

  resolvePath(fileId: string): string {
    return `${this.cacheDir}/${fileId}.bin`;
  }
}
