import { wpComRestClient } from '../../connectivity/WpComRestClient';
import { SiteRecord } from '../../persistence/model/SiteRecord';

export interface BloggingPromptDto {
  id: number;
  text: string;
  date: string;
  answered: boolean;
  respondentsCount: number;
}

export class BloggingPromptsRepository {
  async fetchPrompts(site: SiteRecord): Promise<BloggingPromptDto[]> {
    const path = `sites/${site.siteId}/blogging-prompts/`;
    const response = await wpComRestClient.getV3(path);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw new Error(`blogging prompts failed: ${response.statusCode}`);
    }
    const rows = JSON.parse(response.body) as Array<Record<string, Object>>;
    const out: BloggingPromptDto[] = [];
    for (const row of rows) {
      out.push({
        id: Number(row['id'] ?? 0),
        text: String(row['text'] ?? ''),
        date: String(row['date'] ?? ''),
        answered: row['answered'] === true,
        respondentsCount: Number(row['respondents_count'] ?? 0)
      });
    }
    return out;
  }
}

export const bloggingPromptsRepository: BloggingPromptsRepository = new BloggingPromptsRepository();