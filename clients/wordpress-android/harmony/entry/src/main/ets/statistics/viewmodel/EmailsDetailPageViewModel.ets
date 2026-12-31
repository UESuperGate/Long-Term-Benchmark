import { statsRemoteRepository } from '../repository/StatsRemoteRepository';
import { formatEmailStat } from '../util/StatsFormatter';

export interface EmailListRow {
  title: string;
  opensText: string;
  clicksText: string;
}

export interface EmailsDetailRouteParams {
  state?: string;
  items?: EmailListRow[];
}

@ObservedV2
export class EmailsDetailPageViewModel {
  @Trace state: string = 'loading';
  @Trace items: EmailListRow[] = [];
  private loaded: boolean = false;
  private loading: boolean = false;

  initialize(params?: EmailsDetailRouteParams): void {
    if (params?.state !== undefined && params.items !== undefined) {
      this.state = params.state;
      this.items = params.items;
      this.loaded = this.state === 'loaded';
      return;
    }
    void this.load();
  }

  async load(force: boolean = false): Promise<void> {
    if (this.loading) {
      return;
    }
    if (this.loaded && this.items.length > 0 && !force) {
      return;
    }
    this.loading = true;
    this.state = 'loading';
    const result = await statsRemoteRepository.fetchEmailsSummary();
    this.loading = false;
    if (!result.ok) {
      this.state = 'error';
      return;
    }
    const mapped: EmailListRow[] = [];
    for (let i = 0; i < result.items.length; i++) {
      const row = result.items[i];
      const item: EmailListRow = {
        title: row.title,
        opensText: formatEmailStat(row.opens),
        clicksText: formatEmailStat(row.clicks)
      };
      mapped.push(item);
    }
    this.items = mapped;
    this.loaded = true;
    this.state = 'loaded';
  }

  async retry(): Promise<void> {
    this.loaded = false;
    await this.load(true);
  }
}