import { statsRemoteRepository } from '../repository/StatsRemoteRepository';

export interface StatsViewAllRow {
  label: string;
  value: string;
}

@ObservedV2
export class StatsViewAllPageViewModel {
  @Trace state: string = 'loading';
  @Trace title: string = '';
  @Trace rows: StatsViewAllRow[] = [];
  private viewType: string = 'posts';

  initialize(params?: Record<string, string>): void {
    this.viewType = params?.['ARGS_VIEW_TYPE'] ?? params?.['view_type'] ?? 'posts';
    this.title = this.viewType;
    void this.load();
  }

  async load(): Promise<void> {
    this.state = 'loading';
    const today = new Date().toISOString().substring(0, 10);
    const endpoint = this.viewType === 'referrers' ? 'referrers' : 'top-posts';
    const result = await statsRemoteRepository.fetchTopPosts(endpoint, 'week', 50, today);
    if (!result.ok) {
      this.state = 'error';
      return;
    }
    const mapped: StatsViewAllRow[] = [];
    for (let i = 0; i < result.rows.length; i++) {
      const row = result.rows[i];
      const display: StatsViewAllRow = { label: row.title, value: String(row.views) };
      mapped.push(display);
    }
    this.rows = mapped;
    this.state = this.rows.length === 0 ? 'empty' : 'loaded';
  }

  async retry(): Promise<void> {
    await this.load();
  }
}