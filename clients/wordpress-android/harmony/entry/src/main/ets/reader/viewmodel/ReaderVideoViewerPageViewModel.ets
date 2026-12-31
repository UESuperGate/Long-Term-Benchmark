import { WpUserAgent } from '../../connectivity/WpUserAgent';

@ObservedV2
export class ReaderVideoViewerPageViewModel {
  @Trace url: string = '';
  @Trace progress: number = 100;
  @Trace userAgent: string = '';

  prepare(url: string): void {
    this.url = url;
    this.userAgent = WpUserAgent.getApiUserAgent();
  }

  setProgress(progress: number): void {
    this.progress = Math.max(0, Math.min(100, progress));
  }
}