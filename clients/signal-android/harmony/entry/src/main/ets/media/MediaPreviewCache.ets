export class MediaPreviewCache {
  private static cachedUri: string = '';
  private static cornerRadius: number = 0;

  static setSharedElementPreview(uri: string, radius: number): void {
    MediaPreviewCache.cachedUri = uri;
    MediaPreviewCache.cornerRadius = radius;
  }

  static getSharedElementPreview(): { uri: string; cornerRadius: number } | undefined {
    if (MediaPreviewCache.cachedUri.length === 0) {
      return undefined;
    }
    return { uri: MediaPreviewCache.cachedUri, cornerRadius: MediaPreviewCache.cornerRadius };
  }

  static clear(): void {
    MediaPreviewCache.cachedUri = '';
    MediaPreviewCache.cornerRadius = 0;
  }
}