import { buildAuthorizationHeader } from '../../connectivity/WpHttpAuthHeader';
import { WpComAuthProvider } from '../../connectivity/WpComAuthProvider';

export interface ReaderPhotoViewerArguments {
  image_url?: string;
  is_private?: boolean;
  is_gallery?: boolean;
  content?: string;
  gallery_image_urls?: string[];
}

@ObservedV2
export class ReaderPhotoViewerPageViewModel {
  @Trace urls: string[] = [];
  @Trace index: number = 0;
  @Trace isPrivate: boolean = false;
  @Trace toolbarVisible: boolean = true;
  @Trace titleVisible: boolean = false;
  @Trace loadState: string = 'loading';
  @Trace authHeaders: Record<string, string> = {};
  /** Per-page load states so swiping does not stick on loading from the previous index. */
  @Trace pageLoadStates: string[] = [];

  private unsized(url: string): string {
    return url.split('?')[0].replace(/-\d+x\d+(\.[^.]+)$/, '$1');
  }

  initialize(args: ReaderPhotoViewerArguments): void {
    this.isPrivate = args.is_private === true;
    const auth = WpComAuthProvider.resolveAuth();
    this.authHeaders = buildAuthorizationHeader(auth);
    let initial = args.image_url ?? '';
    let urls: string[] = [];
    if (args.gallery_image_urls && args.gallery_image_urls.length > 0) {
      urls = args.gallery_image_urls.filter((url: string) => url.length > 0);
      if (initial && !urls.includes(initial)) {
        const found = urls.find((url: string) => this.unsized(url) === this.unsized(initial));
        if (found) { initial = found; }
      }
    } else if (args.content) {
      const matches = args.content.match(/<img\b[^>]*\bsrc\s*=\s*["'][^"']+["'][^>]*>/gi) ?? [];
      matches.forEach((tag: string) => {
        const source = tag.match(/\bsrc\s*=\s*["']([^"']+)["']/i);
        if (source && source[1] && !urls.includes(source[1])) { urls.push(source[1]); }
      });
    }
    if (initial && !urls.includes(initial)) { urls.unshift(initial); }
    this.urls = urls;
    this.index = Math.max(0, urls.indexOf(initial));
    this.titleVisible = urls.length > 1 && initial.length > 0;
    this.pageLoadStates = urls.map(() => this.isPrivate ? 'private' : 'loading');
    this.loadState = this.pageLoadStates[this.index] ?? 'loading';
  }

  select(index: number): void {
    this.index = index;
    if (this.pageLoadStates.length <= index) {
      while (this.pageLoadStates.length <= index) {
        this.pageLoadStates.push(this.isPrivate ? 'private' : 'loading');
      }
    }
    this.loadState = this.pageLoadStates[index];
  }

  markPageLoaded(index: number, ok: boolean): void {
    if (index < 0 || index >= this.pageLoadStates.length) {
      return;
    }
    this.pageLoadStates[index] = ok ? 'ready' : 'error';
    if (index === this.index) {
      this.loadState = this.pageLoadStates[index];
    }
  }

  toggleTitle(): void {
    if (this.urls.length > 1) { this.titleVisible = !this.titleVisible; }
  }
}