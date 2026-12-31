import { ReaderTag } from '../model/ReaderTagPage/ReaderTag';
import { ReaderTagDataSource } from '../model/ReaderTagPage/ReaderTagDataSource';
import { ReaderNetworkGate } from '../data/ReaderNetworkGate';

@ObservedV2
export class ReaderTagPageViewModel {
  @Trace tags: ReaderTag[] = [];
  @Trace loaded: boolean = false;
  private initialTagSlugs: string[] = [];
  private capturedInitial: boolean = false;
  readonly source: ReaderTagDataSource = new ReaderTagDataSource();
  onTagListChanged?: (tags: ReaderTag[]) => void = undefined;

  isEmpty(): boolean {
    return this.loaded && this.tags.length === 0;
  }

  async refreshAsync(): Promise<void> {
    this.tags = await this.source.loadFollowedTags();
    this.loaded = true;
    if (!this.capturedInitial) {
      this.capturedInitial = true;
      this.initialTagSlugs = this.tags.map((tag: ReaderTag) => tag.tag_slug);
    }
    if (this.onTagListChanged) {
      this.onTagListChanged(this.tags);
    }
  }

  refresh(): void {
    this.refreshAsync();
  }

  hasChangedSelectedTags(): boolean {
    const current: string[] = this.getSubscribedSlugs();
    if (current.length !== this.initialTagSlugs.length) {
      return true;
    }
    const initialSet: Set<string> = new Set(this.initialTagSlugs);
    for (const slug of current) {
      if (!initialSet.has(slug)) {
        return true;
      }
    }
    return false;
  }

  getSubscribedTags(): ReaderTag[] {
    return this.tags.filter((tag: ReaderTag) => tag.is_following);
  }

  private getSubscribedSlugs(): string[] {
    return this.getSubscribedTags().map((tag: ReaderTag) => tag.tag_slug);
  }

  async toggleFollow(tag: ReaderTag): Promise<Resource | undefined> {
    if (tag.followRequestRunning) {
      return undefined;
    }
    await ReaderNetworkGate.refresh();
    if (!this.source.networkAvailable) {
      return $r('app.string.no_network_message');
    }
    const follow: boolean = !tag.is_following;
    tag.followRequestRunning = true;
    tag.is_following = follow;
    const succeeded: boolean = await this.source.requestToggleFollow(tag, follow);
    tag.followRequestRunning = false;
    if (succeeded) {
      return undefined;
    }
    tag.is_following = !follow;
    await this.refreshAsync();
    return $r('app.string.reader_toast_err_removing_tag');
  }
}