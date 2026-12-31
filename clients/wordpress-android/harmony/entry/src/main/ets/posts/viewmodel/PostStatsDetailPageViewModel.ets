import { formatCompactStatValue } from '../../statistics/util/StatsFormatter';
import { statsRemoteRepository } from '../../statistics/repository/StatsRemoteRepository';

export interface PostStatsDay { date: string; views: number }
export interface PostStatsRow { label: string; value: number; change?: string }
export interface PostStatsParams {
  post_id?: number; post_title?: string; state?: string; errorMessage?: string;
  title?: string; date?: string; totalViews?: number; likes?: number; comments?: number;
  hasPost?: boolean; days?: PostStatsDay[]; weeks?: PostStatsRow[]; years?: PostStatsRow[]; averages?: PostStatsRow[];
}

@ObservedV2
export class PostStatsDetailPageViewModel {
  @Trace state: string = 'loading';
  @Trace data: PostStatsParams = {};
  @Trace selected: number = -1;
  @Trace errorMessage: string = '';
  private postId: number = -1;
  private fallbackTitle: string = '';
  private loaded: boolean = false;
  private loading: boolean = false;

  initialize(params?: PostStatsParams): void {
    this.postId = params?.post_id ?? -1;
    this.fallbackTitle = params?.post_title ?? '';
    if (params?.state !== undefined && (params.days || params.weeks)) {
      this.data = params;
      this.state = params.state;
      this.selected = (params.days?.length ?? 0) - 1;
      this.loaded = true;
      return;
    }
    void this.load();
  }

  async load(force: boolean = false): Promise<void> {
    if (this.loading) {
      return;
    }
    if (this.loaded && !force) {
      return;
    }
    if (this.postId < 0) {
      this.errorMessage = 'An unexpected error occurred';
      this.state = 'error';
      return;
    }
    this.loading = true;
    this.state = 'loading';
    const result = await statsRemoteRepository.fetchPostStats(this.postId);
    this.loading = false;
    if (!result.ok || result.data === undefined) {
      if (result.error === 'no_site') {
        this.errorMessage = 'No site selected';
      } else if (result.error === 'unexpected') {
        this.errorMessage = 'An unexpected error occurred';
      } else {
        this.errorMessage = '';
      }
      this.state = 'error';
      return;
    }
    const payload = result.data;
    const title = payload.title.length > 0 ? payload.title : this.fallbackTitle;
    this.data = {
      post_id: this.postId,
      post_title: this.fallbackTitle,
      title,
      date: payload.date,
      totalViews: payload.totalViews,
      likes: payload.likes,
      comments: payload.comments,
      hasPost: payload.hasPost,
      days: payload.days,
      weeks: PostStatsDetailPageViewModel.mapWeekRows(payload.weeks),
      years: PostStatsDetailPageViewModel.mapYearRows(payload.years),
      averages: PostStatsDetailPageViewModel.mapAverageRows(payload.averages)
    };
    this.selected = payload.days.length > 0 ? payload.days.length - 1 : -1;
    this.loaded = true;
    this.state = 'loaded';
  }

  formatMetric(value: number): string {
    return formatCompactStatValue(value);
  }

  private static mapWeekRows(rows: PostStatsRow[]): PostStatsRow[] {
    const mapped: PostStatsRow[] = [];
    for (let i = 0; i < rows.length; i++) {
      const w = rows[i];
      const row: PostStatsRow = { label: w.label, value: w.value, change: w.change };
      mapped.push(row);
    }
    return mapped;
  }

  private static mapYearRows(rows: PostStatsRow[]): PostStatsRow[] {
    const mapped: PostStatsRow[] = [];
    for (let i = 0; i < rows.length; i++) {
      const y = rows[i];
      const row: PostStatsRow = { label: y.label, value: y.value };
      mapped.push(row);
    }
    return mapped;
  }

  private static mapAverageRows(rows: PostStatsRow[]): PostStatsRow[] {
    const mapped: PostStatsRow[] = [];
    for (let i = 0; i < rows.length; i++) {
      const a = rows[i];
      const row: PostStatsRow = { label: a.label, value: a.value };
      mapped.push(row);
    }
    return mapped;
  }

  async retry(): Promise<void> {
    this.loaded = false;
    await this.load(true);
  }

  shift(offset: number): void {
    const count = this.data.days?.length ?? 0;
    const target = this.selected + offset;
    if (target >= Math.max(0, count - 14) && target < count) {
      this.selected = target;
    }
  }
}