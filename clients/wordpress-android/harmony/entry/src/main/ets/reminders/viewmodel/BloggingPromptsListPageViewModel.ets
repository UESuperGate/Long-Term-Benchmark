import { SiteRecord } from '../../persistence/model/SiteRecord';
import { bloggingPromptsRepository } from '../repository/BloggingPromptsRepository';

export interface BloggingPromptRow {
  id: number
  text: string
  formattedDate: string
  answersCount: number
  isAnswered: boolean
}

export interface BloggingPromptsListParams {
  site?: SiteRecord;
  mockState?: string;
  mockPrompts?: BloggingPromptRow[];
}

@ObservedV2
export class BloggingPromptsListPageViewModel {
  @Trace state: string = 'loading'
  @Trace prompts: BloggingPromptRow[] = []

  async start(params: BloggingPromptsListParams | undefined): Promise<void> {
    if (params?.mockState) {
      this.state = params.mockState;
      this.prompts = params.mockPrompts ?? [];
      return;
    }
    if (!params?.site) {
      this.state = 'empty';
      return;
    }
    try {
      const rows = await bloggingPromptsRepository.fetchPrompts(params.site);
      const mapped: BloggingPromptRow[] = [];
      for (let i = 0; i < rows.length; i++) {
        const row = rows[i];
        const item: BloggingPromptRow = {
          id: row.id,
          text: row.text,
          formattedDate: row.date,
          answersCount: row.respondentsCount,
          isAnswered: row.answered
        };
        mapped.push(item);
      }
      this.prompts = mapped;
      this.state = this.prompts.length === 0 ? 'empty' : 'content';
    } catch (_e) {
      this.state = 'networkError';
    }
  }
}