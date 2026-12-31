import { MediaRecord } from '../../persistence/model/MediaRecord';

/** Glide target selection order from MediaGridAdapter.java:146 */
export function pickGridThumbnail(media: MediaRecord, photonEnabled: boolean, screenWidthPx: number): string {
  if (media.mimeType.startsWith('image/')) {
    if (media.thumbnailUrl.length > 0) {
      return media.thumbnailUrl;
    }
    if (photonEnabled && media.url.length > 0) {
      return `${media.url}?w=${screenWidthPx}`;
    }
    return media.url;
  }
  if (media.mimeType.startsWith('video/')) {
    if (media.thumbnailUrl.length > 0 && !media.thumbnailUrl.endsWith('.mp4')) {
      return media.thumbnailUrl;
    }
    if (media.filePath.length > 0) {
      return media.filePath;
    }
    return media.url;
  }
  return '';
}