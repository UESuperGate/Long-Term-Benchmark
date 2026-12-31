export type MediaOverviewTab = 'media' | 'docs' | 'links';

export interface MediaOverviewItem {
  id: string;
  title: string;
  timestamp: number;
  tab: MediaOverviewTab;
}

export class MediaOverviewRepository {
  static loadForThread(threadId: number | undefined, sortNewestFirst: boolean): MediaOverviewItem[] {
    const base: MediaOverviewItem[] = [
      { id: 'm1', title: 'Photo', timestamp: Date.now() - 3600000, tab: 'media' },
      { id: 'm2', title: 'Video clip', timestamp: Date.now() - 7200000, tab: 'media' },
      { id: 'd1', title: 'Invoice.pdf', timestamp: Date.now() - 86400000, tab: 'docs' },
      { id: 'l1', title: 'https://signal.org', timestamp: Date.now() - 172800000, tab: 'links' },
    ];
    if (threadId === undefined || threadId < 0) {
      return base.sort((a, b) => MediaOverviewRepository.compare(a, b, sortNewestFirst));
    }
    return base
      .filter((_item, index) => index < 3)
      .sort((a, b) => MediaOverviewRepository.compare(a, b, sortNewestFirst));
  }

  static threadTitle(threadId: number | undefined): string {
    if (threadId === undefined || threadId < 0) {
      return 'All threads';
    }
    return `Thread ${threadId}`;
  }

  private static compare(a: MediaOverviewItem, b: MediaOverviewItem, newestFirst: boolean): number {
    return newestFirst ? b.timestamp - a.timestamp : a.timestamp - b.timestamp;
  }
}