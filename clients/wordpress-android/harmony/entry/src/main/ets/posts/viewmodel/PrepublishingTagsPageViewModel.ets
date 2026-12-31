import {
  PrepublishingTagsParams,
  PrepublishingTagsUiState
} from '../model/PrepublishingTagsPage/PrepublishingTagsModels';

// PrepublishingTagsViewModel.kt
@ObservedV2
export class PrepublishingTagsPageViewModel {
  @Trace uiState: PrepublishingTagsUiState = new PrepublishingTagsUiState();
  @Trace draftInput: string = '';

  onDismissKeyboard: () => void = () => {};
  onNavigateHome: () => void = () => {};

  private static readonly SEPARATOR: string = ',';
  private static readonly PERSIST_THROTTLE_DELAY_MS: number = 500;

  private isStarted: boolean = false;
  private allTags: string[] = [];
  private currentFilter: string = '';
  private initialTags: string[] = [];
  private selectedTags: string[] = [];
  private persistTimer: number = -1;
  private pendingWrite: boolean = false;

  // TODO(data-layer): EditPostRepository + GetPostTagsUseCase / UpdatePostTagsUseCase
  private mockPostTagsCsv: string = '';

  start(params: PrepublishingTagsParams | undefined): void {
    if (params !== undefined && params.mockScenario === 'with-tags') {
      this.mockPostTagsCsv = 'test,nature';
    }
    if (this.isStarted) {
      this.updateUiState();
      return;
    }
    this.isStarted = true;

    this.allTags = this.loadMockSiteTags();
    const rawTags: string[] = this.parseTags(this.mockPostTagsCsv);
    this.initialTags = this.distinctCaseInsensitive(rawTags);
    this.selectedTags = this.initialTags.slice();

    if (rawTags.length !== this.initialTags.length) {
      this.persistAndRefresh();
    } else {
      this.updateUiState();
    }
  }

  onSiteTagsChanged(siteTags: string[]): void {
    this.allTags = siteTags.slice();
    this.updateUiState();
  }

  onRawTextInput(rawText: string): void {
    if (rawText.indexOf(',') >= 0 || rawText.indexOf('\n') >= 0) {
      const normalized: string = rawText.split('\n').join(',');
      const parts: string[] = normalized.split(',');
      for (let i: number = 0; i < parts.length - 1; i++) {
        this.onTagAdded(parts[i]);
      }
      const remainder: string = parts[parts.length - 1];
      this.draftInput = remainder;
      this.onInputChanged(remainder);
    } else {
      this.draftInput = rawText;
      this.onInputChanged(rawText);
    }
  }

  onInputChanged(input: string): void {
    this.currentFilter = input.trim();
    this.updateUiState();
  }

  onTagAdded(tag: string): void {
    const cleaned: string = tag.trim();
    this.currentFilter = '';
    this.draftInput = '';
    if (cleaned.length === 0 || this.containsIgnoreCase(this.selectedTags, cleaned)) {
      this.updateUiState();
      return;
    }
    this.selectedTags.push(cleaned);
    this.persistAndRefresh();
  }

  onTagRemoved(tag: string): void {
    const target: string = tag.toLowerCase();
    const kept: string[] = [];
    let removed: boolean = false;
    for (let i: number = 0; i < this.selectedTags.length; i++) {
      if (this.selectedTags[i].toLowerCase() === target) {
        removed = true;
      } else {
        kept.push(this.selectedTags[i]);
      }
    }
    if (removed) {
      this.selectedTags = kept;
      this.persistAndRefresh();
    }
  }

  onLastTagRemoved(): void {
    if (this.selectedTags.length > 0) {
      this.selectedTags.pop();
      this.persistAndRefresh();
    }
  }

  commitPendingTag(): void {
    this.onTagAdded(this.currentFilter);
  }

  handleBackNavigation(): void {
    this.commitPendingTag();
    // Analytics (Stat.EDITOR_POST_TAGS_CHANGED) deferred to data layer / host
    this.onBackButtonClicked();
  }

  onBackButtonClicked(): void {
    this.flushPendingTags();
    this.onDismissKeyboard();
    this.onNavigateHome();
  }

  wereTagsChanged(): boolean {
    const current: Set<string> = new Set<string>(this.selectedTags);
    const initial: Set<string> = new Set<string>(this.initialTags);
    if (current.size !== initial.size) {
      return true;
    }
    let changed: boolean = false;
    current.forEach((value: string) => {
      if (!initial.has(value)) {
        changed = true;
      }
    });
    return changed;
  }

  onPageDisappear(): void {
    this.commitPendingTag();
    this.flushPendingTags();
  }

  private persistAndRefresh(): void {
    this.updateUiState();
    this.pendingWrite = true;
    if (this.persistTimer >= 0) {
      clearTimeout(this.persistTimer);
    }
    this.persistTimer = setTimeout(() => {
      this.writePendingTags();
      this.persistTimer = -1;
    }, PrepublishingTagsPageViewModel.PERSIST_THROTTLE_DELAY_MS);
  }

  private flushPendingTags(): void {
    if (this.persistTimer >= 0) {
      clearTimeout(this.persistTimer);
      this.persistTimer = -1;
    }
    this.writePendingTags();
  }

  private writePendingTags(): void {
    if (!this.pendingWrite) {
      return;
    }
    this.pendingWrite = false;
    this.mockPostTagsCsv = this.selectedTags.join(PrepublishingTagsPageViewModel.SEPARATOR);
    // TODO(data-layer): updatePostTagsUseCase.updateTags(mockPostTagsCsv, editPostRepository)
  }

  private updateUiState(): void {
    this.uiState = new PrepublishingTagsUiState(this.selectedTags.slice(), this.computeSuggestions());
  }

  private computeSuggestions(): string[] {
    const filter: string = this.currentFilter.toLowerCase();
    const filtered: string[] = [];
    for (let i: number = 0; i < this.allTags.length; i++) {
      const tagName: string = this.allTags[i];
      if (!this.containsIgnoreCase(this.selectedTags, tagName) &&
        (filter.length === 0 || tagName.toLowerCase().indexOf(filter) >= 0)) {
        filtered.push(tagName);
      }
    }
    return this.distinctCaseInsensitive(filtered);
  }

  private loadMockSiteTags(): string[] {
    // TODO(data-layer): taxonomyStore.getTagsForSite + StringEscapeUtils.unescapeHtml4
    return ['travel', 'food', 'photography', 'nature', 'news'];
  }

  private distinctCaseInsensitive(items: string[]): string[] {
    const seen: Set<string> = new Set<string>();
    const out: string[] = [];
    for (let i: number = 0; i < items.length; i++) {
      const lower: string = items[i].toLowerCase();
      if (!seen.has(lower)) {
        seen.add(lower);
        out.push(items[i]);
      }
    }
    return out;
  }

  private containsIgnoreCase(list: string[], candidate: string): boolean {
    const lower: string = candidate.toLowerCase();
    for (let i: number = 0; i < list.length; i++) {
      if (list[i].toLowerCase() === lower) {
        return true;
      }
    }
    return false;
  }

  private parseTags(tags: string): string[] {
    if (tags.length === 0) {
      return [];
    }
    const raw: string[] = tags.split(PrepublishingTagsPageViewModel.SEPARATOR);
    const out: string[] = [];
    for (let i: number = 0; i < raw.length; i++) {
      const trimmed: string = raw[i].trim();
      if (trimmed.length > 0) {
        out.push(trimmed);
      }
    }
    return out;
  }
}