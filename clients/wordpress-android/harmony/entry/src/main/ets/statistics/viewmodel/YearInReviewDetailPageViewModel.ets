import { statsRemoteRepository, YearInReviewRow } from '../repository/StatsRemoteRepository';
import { formatCompactStatValue } from '../util/StatsFormatter';

export interface YearCardModel {
  year: string;
  title: string;
  posts: string;
  comments: string;
  avgComments: string;
  likes: string;
  avgLikes: string;
  words: string;
  avgWords: string;
}

export interface YearInReviewParams {
  state?: string;
  cards?: YearCardModel[];
}

@ObservedV2
export class YearInReviewDetailPageViewModel {
  @Trace state: string = 'loading';
  @Trace cards: YearCardModel[] = [];
  @Trace errorMessage: string = '';
  private loaded: boolean = false;
  private loading: boolean = false;

  initialize(params?: YearInReviewParams): void {
    if (params?.state !== undefined && params.cards !== undefined) {
      this.state = params.state;
      this.cards = params.cards;
      this.loaded = true;
      return;
    }
    void this.load();
  }

  private mapRow(row: YearInReviewRow): YearCardModel {
    return {
      year: row.year,
      title: `${row.year} in review`,
      posts: formatCompactStatValue(row.totalPosts),
      comments: formatCompactStatValue(row.totalComments),
      avgComments: formatCompactStatValue(row.avgComments),
      likes: formatCompactStatValue(row.totalLikes),
      avgLikes: formatCompactStatValue(row.avgLikes),
      words: formatCompactStatValue(row.totalWords),
      avgWords: formatCompactStatValue(row.avgWords)
    };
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
    const result = await statsRemoteRepository.fetchYearInReview(force);
    this.loading = false;
    if (!result.ok) {
      this.errorMessage = result.error === 'no_site' ? 'No site selected' :
        result.error === 'unexpected' ? 'An unexpected error occurred' : '';
      this.state = 'error';
      return;
    }
    this.cards = result.rows.map((row) => this.mapRow(row));
    this.loaded = true;
    this.state = 'loaded';
  }

  async retry(): Promise<void> {
    this.loaded = false;
    await this.load(true);
  }
}