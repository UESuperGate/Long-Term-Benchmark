/*
 * ArkTS port of ui/rs/data/MediaDisplayUrl.kt (WordPress Android 27.7).
 */
import { MediaItem } from '../../../sdk/Sdk';

export const MAX_HERO_RENDER_WIDTH_PX: number = 1024;
const ASPECT_TOLERANCE: number = 0.05;

export class FeaturedImageUrls {
  thumbnail: string;
  hero: string;

  constructor(thumbnail: string, hero: string) {
    this.thumbnail = thumbnail;
    this.hero = hero;
  }
}

export class ScaledSize {
  width: number;
  height: number;
  url: string;

  constructor(width: number, height: number, url: string) {
    this.width = width;
    this.height = height;
    this.url = url;
  }

  usableWidthFor(displayAspect: number | null): number {
    if (displayAspect === null || this.height <= 0) {
      return this.width;
    }
    if (this.width / this.height > displayAspect) {
      return Math.trunc(this.height * displayAspect);
    }
    return this.width;
  }

  matchesRatio(ratio: number): boolean {
    return this.height > 0 && Math.abs(this.width / this.height - ratio) <= ratio * ASPECT_TOLERANCE;
  }
}

export class MediaImage {
  sourceUrl: string;
  sourceWidth: number;
  sourceHeight: number;
  sizes: ScaledSize[];

  constructor(sourceUrl: string, sourceWidth: number, sourceHeight: number, sizes: ScaledSize[]) {
    this.sourceUrl = sourceUrl;
    this.sourceWidth = sourceWidth;
    this.sourceHeight = sourceHeight;
    this.sizes = sizes;
  }

  static fromMediaItem(item: MediaItem): MediaImage {
    const sizes: ScaledSize[] = item.sizes.map((s) => new ScaledSize(s.width, s.height, s.url));
    sizes.sort((a: ScaledSize, b: ScaledSize) => a.width - b.width);
    return new MediaImage(item.sourceUrl, item.width, item.height, sizes);
  }

  toDisplayUrl(
    isPhotonCapable: boolean,
    isWpComRest: boolean,
    widthPx: number,
    heightPx: number,
    maxRenderWidthPx: number = Number.MAX_SAFE_INTEGER
  ): string {
    const displayAspect: number | null = heightPx > 0 ? widthPx / heightPx : null;
    const url = isPhotonCapable
      ? this.sourceUrl
      : (this.renderAtLeast(Math.min(widthPx, maxRenderWidthPx), displayAspect) ?? this.sourceUrl);
    if (!isWpComRest) {
      return url;
    }
    const sep = url.includes('?') ? '&' : '?';
    if (isPhotonCapable && heightPx > 0) {
      return `${url}${sep}resize=${widthPx},${heightPx}`;
    }
    return `${url}${sep}w=${widthPx}`;
  }

  private renderAtLeast(targetWidth: number, displayAspect: number | null): string | null {
    if (this.sourceWidth <= 0 || this.sourceHeight <= 0) {
      return null;
    }
    const sourceRatio = this.sourceWidth / this.sourceHeight;
    for (let i = 0; i < this.sizes.length; i++) {
      const s = this.sizes[i];
      if (s.usableWidthFor(displayAspect) >= targetWidth &&
        (s.matchesRatio(sourceRatio) || (displayAspect !== null && s.matchesRatio(displayAspect)))) {
        return s.url;
      }
    }
    return null;
  }
}
