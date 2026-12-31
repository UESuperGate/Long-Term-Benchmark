export interface GutenbergEmbedWebViewPageParams {
  content?: string;
  title?: string;
}

const EMBED_CENTER_CSS =
  'body{margin:0;background:#000;display:flex;align-items:center;}';

@ObservedV2
export class GutenbergEmbedWebViewPageViewModel {
  @Trace title: string = '';
  @Trace htmlContent: string = '';
  @Trace dataUrl: string = '';
  @Trace progress: number = 0;
  @Trace showProgress: boolean = false;

  private hideProgressTimer: number = -1;

  initialize(params: GutenbergEmbedWebViewPageParams): void {
    this.title = params.title ?? '';
    this.htmlContent = params.content ?? '';
    this.dataUrl = GutenbergEmbedWebViewPageViewModel.toDataUrl(this.htmlContent);
    this.progress = 0;
    this.showProgress = this.dataUrl.length > 0;
  }

  static toDataUrl(html: string): string {
    if (html.length === 0) {
      return '';
    }
    return `data:text/html;charset=utf-8,${encodeURIComponent(html)}`;
  }

  static pageStartScript(): string {
    const escaped = EMBED_CENTER_CSS.replace(/'/g, "\\'");
    return `(()=>{const c='${escaped}';const s=document.createElement('style');s.textContent=c;document.head.append(s);})()`;
  }

  onProgressChanged(value: number, scheduleHide: (delayMs: number) => void): void {
    if (value >= 100) {
      this.progress = 100;
      scheduleHide(1500);
      return;
    }
    if (this.hideProgressTimer >= 0) {
      clearTimeout(this.hideProgressTimer);
      this.hideProgressTimer = -1;
    }
    this.showProgress = true;
    this.progress = value;
  }

  scheduleProgressHide(delayMs: number, runner: (fn: () => void, delay: number) => number): void {
    if (this.hideProgressTimer >= 0) {
      clearTimeout(this.hideProgressTimer);
    }
    this.hideProgressTimer = runner(() => {
      this.showProgress = false;
      this.hideProgressTimer = -1;
    }, delayMs);
  }

  clearTimers(): void {
    if (this.hideProgressTimer >= 0) {
      clearTimeout(this.hideProgressTimer);
      this.hideProgressTimer = -1;
    }
  }
}