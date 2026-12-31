import { TermCacheStore } from '../../persistence/TermCacheStore';
import { SiteTagItem } from '../model/PostSettingsTagsPage2/PostSettingsTagsModels';

@ObservedV2
export class PostSettingsTagsPage2ViewModel {
  @Trace tagsText: string = '';
  @Trace filteredTags: SiteTagItem[] = [];
  private allTags: SiteTagItem[] = [];
  private baselineTags: string | null = null;
  private localSiteId: number = 0;
  onTagsSelected: (value: string) => void = () => {};

  constructor() {
    this.filteredTags = [];
  }

  async configureSite(localSiteId: number): Promise<void> {
    this.localSiteId = localSiteId;
    await this.refreshAllTags();
  }

  static mockSiteTags(): SiteTagItem[] {
    return [
      { termId: 1, name: 'News' },
      { termId: 2, name: 'Travel' },
      { termId: 3, name: 'Photography' },
      { termId: 4, name: 'Design' },
      { termId: 5, name: 'WordPress' },
      { termId: 6, name: 'Updates' }
    ];
  }

  setTagsFromArguments(tags: string | null | undefined): void {
    this.baselineTags = tags !== undefined && tags !== null ? tags : null;
    if (tags !== undefined && tags !== null && tags.length > 0) {
      let value: string = tags + ',';
      value = PostSettingsTagsPage2ViewModel.unescapeHtml4(value);
      this.tagsText = value;
    } else {
      this.tagsText = '';
    }
    this.applyFilter();
    this.notifyParent();
  }

  async refreshAllTags(): Promise<void> {
    const terms = await TermCacheStore.listTerms(this.localSiteId, 'post_tag');
    if (terms.length === 0) {
      this.allTags = PostSettingsTagsPage2ViewModel.mockSiteTags();
    } else {
      const tags: SiteTagItem[] = [];
      for (let i = 0; i < terms.length; i++) {
        const term = terms[i];
        const item: SiteTagItem = { termId: term.remoteId, name: term.name };
        tags.push(item);
      }
      this.allTags = tags;
    }
    this.applyFilter();
  }

  handleTextChange(raw: string): void {
    let value: string = raw;
    if (value.indexOf('\n') >= 0) {
      value = value.replace(/\n/g, '');
      if (value.length > 0 && !value.endsWith(',')) {
        value = value.concat(',');
      }
    }
    this.tagsText = value;
    this.applyFilter();
    this.notifyParent();
  }

  appendCommaOnEnter(): void {
    const current: string = this.tagsText;
    if (current.length > 0 && !current.endsWith(',')) {
      this.tagsText = current.concat(',');
      this.applyFilter();
      this.notifyParent();
    }
  }

  onSuggestionSelected(selectedTag: string): void {
    const text: string = this.tagsText;
    let updated: string;
    const endIndex: number = text.lastIndexOf(',');
    if (endIndex === -1) {
      updated = selectedTag;
    } else {
      updated = text.substring(0, endIndex + 1) + selectedTag;
    }
    updated = updated.concat(',');
    updated = PostSettingsTagsPage2ViewModel.unescapeHtml4(updated);
    this.tagsText = updated;
    this.applyFilter();
    this.notifyParent();
  }

  wereTagsChanged(): boolean {
    if (this.baselineTags !== null) {
      return this.baselineTags !== this.tagsText;
    }
    return this.tagsText.length > 0;
  }

  suggestionKey(item: SiteTagItem): string {
    return `${item.termId}:${item.name}`;
  }

  private notifyParent(): void {
    this.onTagsSelected(this.tagsText);
  }

  private applyFilter(): void {
    const text: string = this.tagsText;
    const endIndex: number = text.lastIndexOf(',');
    let needle: string;
    if (endIndex === -1) {
      needle = text;
    } else {
      needle = text.substring(endIndex + 1).trim();
    }
    const lowered: string = needle.toLowerCase();
  const filtered: SiteTagItem[] = [];
    if (needle.length === 0) {
      for (let i: number = 0; i < this.allTags.length; i++) {
        filtered.push(this.allTags[i]);
      }
    } else {
      for (let i: number = 0; i < this.allTags.length; i++) {
        const tag: SiteTagItem = this.allTags[i];
        if (tag.name.toLowerCase().indexOf(lowered) >= 0) {
          filtered.push(tag);
        }
      }
    }
    this.filteredTags = filtered;
  }

  private static unescapeHtml4(value: string): string {
    let out: string = value;
    out = out.replace(/&amp;/g, '&');
    out = out.replace(/&lt;/g, '<');
    out = out.replace(/&gt;/g, '>');
    out = out.replace(/&quot;/g, '"');
    out = out.replace(/&#39;/g, '\'');
    return out;
  }
}