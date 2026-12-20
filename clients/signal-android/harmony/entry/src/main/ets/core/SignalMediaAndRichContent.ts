// Ported from org.thoughtcrime.securesms.{audio, media, mediapreview, mediasend, mediaoverview, video, scribbles, emoji, giph, stickers, keyboard, blurhash, wallpaper, linkpreview, maps, sharing} + video/lib + image-editor/lib
// Source boundary: Signal Android v7.40.2 (556bcda58ae6).

export interface MediaSendDraft {
  uri: string;
  mimeType: string;
  caption: string;
  quality: 'standard' | 'high';
  trimStartMs: number;
  trimEndMs: number;
}

export interface LinkPreviewMetadata {
  url: string;
  title: string;
  description: string;
  imageUrl: string;
}

export function isAllowedLinkPreviewUrl(url: string): boolean {
  return /^https:\/\/[^\s/$.?#].[^\s]*$/i.test(url.trim());
}

export function validateVideoTrimRange(startMs: number, endMs: number, totalDurationMs: number): boolean {
  return startMs >= 0 && endMs > startMs && endMs <= totalDurationMs;
}

export interface BlurHashCheckResult {
  valid: boolean;
  length: number;
}

export function decodeBlurHashHeader(hash: string): BlurHashCheckResult {
  const clean = hash.trim();
  return { valid: clean.length >= 6 && /^[0-9A-Za-z#$%*+,\-.:;=?@[\]^_{|}~]+$/.test(clean), length: clean.length };
}

export function recentEmojiPush(recents: string[], emoji: string, limit: number = 24): string[] {
  const clean = emoji.trim();
  if (!clean) return recents.slice();
  return [clean].concat(recents.filter((e: string) => e !== clean)).slice(0, limit);
}

export function formatLocationShareUri(lat: number, lon: number): string {
  return 'https://maps.google.com/maps?q=' + lat.toFixed(6) + ',' + lon.toFixed(6);
}
