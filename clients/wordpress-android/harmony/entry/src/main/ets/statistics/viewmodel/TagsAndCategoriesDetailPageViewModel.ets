import { statsRemoteRepository, TagsGroupRow } from '../repository/StatsRemoteRepository';
import { formatCompactStatValue } from '../util/StatsFormatter';

export interface DetailTag {
  name: string;
  tagType: string;
  link: string;
}

export interface DetailTagGroup {
  name: string;
  views: number;
  viewsText: string;
  link: string;
  tags: DetailTag[];
}

export interface TagsDetailParams {
  state?: string;
  items?: DetailTagGroup[];
  errorMessage?: string;
}

@ObservedV2
export class TagsAndCategoriesDetailPageViewModel {
  @Trace state: string = 'loading';
  @Trace items: DetailTagGroup[] = [];
  @Trace errorMessage: string = '';
  private loaded: boolean = false;
  private loading: boolean = false;

  initialize(params?: TagsDetailParams): void {
    if (params?.state !== undefined) {
      this.state = params.state;
      this.items = params.items ?? [];
      this.errorMessage = params.errorMessage ?? '';
      this.loaded = this.state === 'loaded';
      if (this.items.length === 0 && this.state === 'loaded') {
        this.state = 'empty';
      }
      return;
    }
    void this.load();
  }

  barWidth(views: number): number {
    if (this.items.length === 0) {
      return 0;
    }
    const maxViews = this.items[0].views;
    if (maxViews <= 0) {
      return 0;
    }
    return Math.min(100, Math.round((views / maxViews) * 100));
  }

  async load(force: boolean = false): Promise<void> {
    if (this.loading) {
      return;
    }
    if (this.loaded && !force) {
      return;
    }
    this.loading = true;
    this.state = 'loading';
    const result = await statsRemoteRepository.fetchTags(100, force);
    this.loading = false;
    if (!result.ok) {
      if (result.error === 'no_site') {
        this.errorMessage = 'No site selected';
      } else {
        this.errorMessage = '';
      }
      this.state = 'error';
      return;
    }
    const groups: DetailTagGroup[] = [];
    for (let i = 0; i < result.groups.length; i++) {
      const group = result.groups[i];
      const row: DetailTagGroup = {
        name: group.name,
        views: group.views,
        viewsText: formatCompactStatValue(group.views),
        link: group.link,
        tags: group.tags
      };
      groups.push(row);
    }
    this.items = groups;
    this.loaded = true;
    this.state = this.items.length === 0 ? 'empty' : 'loaded';
  }

  async retry(): Promise<void> {
    this.loaded = false;
    await this.load(true);
  }
}