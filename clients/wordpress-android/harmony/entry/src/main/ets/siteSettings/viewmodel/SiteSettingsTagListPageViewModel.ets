import { isNetworkAvailable } from '../../connectivity/WpNetworkAvailability';
import { taxonomyRepository } from '../../posts/repository/TaxonomyRepository';
import { SiteRecord } from '../../persistence/model/SiteRecord';
import { Tag } from '../model/SiteSettingsTagListPage/Tag';

@ObservedV2
export class SiteSettingsTagListPageViewModel {
  @Trace tags: Tag[] = [];
  @Trace query: string = '';
  @Trace state: string = 'loading';
  @Trace progressVisible: boolean = false;

  site: SiteRecord | undefined = undefined;

  async start(site: SiteRecord | undefined): Promise<void> {
    this.site = site;
    if (site === undefined) {
      this.state = 'error';
      return;
    }
    await this.reload();
  }

  async reload(): Promise<void> {
    if (this.site === undefined) {
      return;
    }
    this.state = 'loading';
    if (!isNetworkAvailable()) {
      this.state = 'offline';
      return;
    }
    try {
      const rows = await taxonomyRepository.fetchTags(this.site);
      this.tags = rows.map((row) => new Tag(row.id, row.name, '', row.count));
      this.state = this.tags.length === 0 ? 'empty' : 'content';
    } catch (_e) {
      this.state = 'error';
    }
  }

  filtered(): Tag[] {
    const q = this.query.trim().toLocaleLowerCase();
    const sorted = [...this.tags].sort((a: Tag, b: Tag) => a.name.localeCompare(b.name));
    if (!q) {
      return sorted;
    }
    return sorted.filter((tag: Tag) => tag.name.toLocaleLowerCase().includes(q));
  }
}