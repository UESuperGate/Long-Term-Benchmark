import { Cancellable, MainScheduler } from '../../../../sdk/Sdk';
import { EditPostRepository, GetPostTagsUseCase, UpdatePostTagsUseCase } from '../../PostTaxonomyUseCases';

export class PrepublishingTagsUiState {
  selectedTags: string[];
  suggestions: string[];

  constructor(selectedTags: string[] = [], suggestions: string[] = []) {
    this.selectedTags = selectedTags;
    this.suggestions = suggestions;
  }
}

export class PrepublishingTagsViewModel {
  private static readonly SEPARATOR: string = ',';
  private static readonly PERSIST_THROTTLE_DELAY_MS: number = 500;

  private getPostTagsUseCase: GetPostTagsUseCase;
  private updatePostTagsUseCase: UpdatePostTagsUseCase;
  private mainScheduler: MainScheduler;

  private isStarted: boolean = false;
  private editPostRepository: EditPostRepository | null = null;

  private allTags: string[] = [];
  currentFilter: string = '';
  private initialTags: string[] = [];
  private selectedTags: string[] = [];
  private persistJob: Cancellable | null = null;
  private pendingWrite: boolean = false;

  uiState: PrepublishingTagsUiState = new PrepublishingTagsUiState();
  onNavigateToHome: (() => void) | null = null;

  constructor(
    getPostTagsUseCase: GetPostTagsUseCase,
    updatePostTagsUseCase: UpdatePostTagsUseCase,
    mainScheduler: MainScheduler,
  ) {
    this.getPostTagsUseCase = getPostTagsUseCase;
    this.updatePostTagsUseCase = updatePostTagsUseCase;
    this.mainScheduler = mainScheduler;
  }

  start(editPostRepository: EditPostRepository, siteTags: string[] = []): void {
    this.editPostRepository = editPostRepository;
    this.allTags = siteTags.slice();

    if (this.isStarted) {
      this.updateUiState();
      return;
    }
    this.isStarted = true;

    const rawTags = this.parseTags(this.getPostTagsUseCase.getTags(editPostRepository));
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
      const normalized = rawText.split('\n').join(',');
      const parts = normalized.split(',');
      for (let i = 0; i < parts.length - 1; i++) {
        const cleaned = parts[i].trim();
        if (cleaned.length > 0) {
          this.onTagAdded(cleaned);
        }
      }
      this.onInputChanged(parts[parts.length - 1]);
    } else {
      this.onInputChanged(rawText);
    }
  }

  onInputChanged(input: string): void {
    this.currentFilter = input.trim();
    this.updateUiState();
  }

  onTagAdded(tag: string): void {
    const cleaned = tag.trim();
    this.currentFilter = '';
    if (cleaned.length === 0 || this.containsIgnoreCase(this.selectedTags, cleaned)) {
      this.updateUiState();
      return;
    }
    this.selectedTags.push(cleaned);
    this.persistAndRefresh();
  }

  onTagRemoved(tag: string): void {
    const target = tag.toLowerCase();
    const kept: string[] = [];
    let removed = false;
    for (let i = 0; i < this.selectedTags.length; i++) {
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

  onBackButtonClicked(): void {
    this.flushPendingTags();
    if (this.onNavigateToHome !== null) {
      this.onNavigateToHome();
    }
  }

  wereTagsChanged(): boolean {
    const currentSet = new Set<string>(this.selectedTags);
    const initialSet = new Set<string>(this.initialTags);
    if (currentSet.size !== initialSet.size) {
      return true;
    }
    let changed = false;
    currentSet.forEach((value: string): void => {
      if (!initialSet.has(value)) {
        changed = true;
      }
    });
    return changed;
  }

  onCleared(): void {
    this.commitPendingTag();
    this.flushPendingTags();
  }

  private persistAndRefresh(): void {
    this.updateUiState();
    this.pendingWrite = true;
    if (this.persistJob !== null) {
      this.persistJob.cancel();
    }
    this.persistJob = this.mainScheduler.postDelayed(
      PrepublishingTagsViewModel.PERSIST_THROTTLE_DELAY_MS,
      (): void => {
        this.writePendingTags();
      },
    );
  }

  private flushPendingTags(): void {
    if (this.persistJob !== null) {
      this.persistJob.cancel();
      this.persistJob = null;
    }
    this.writePendingTags();
  }

  private writePendingTags(): void {
    if (!this.pendingWrite || this.editPostRepository === null) {
      return;
    }
    this.pendingWrite = false;
    this.updatePostTagsUseCase.updateTags(
      this.selectedTags.join(PrepublishingTagsViewModel.SEPARATOR),
      this.editPostRepository,
    );
  }

  private updateUiState(): void {
    this.uiState = new PrepublishingTagsUiState(this.selectedTags.slice(), this.computeSuggestions());
  }

  private computeSuggestions(): string[] {
    const filter = this.currentFilter.toLowerCase();
    const filtered: string[] = [];
    for (let i = 0; i < this.allTags.length; i++) {
      const tagName = this.allTags[i];
      if (!this.containsIgnoreCase(this.selectedTags, tagName) &&
        (filter.length === 0 || tagName.toLowerCase().indexOf(filter) >= 0)) {
        filtered.push(tagName);
      }
    }
    return this.distinctCaseInsensitive(filtered);
  }

  private distinctCaseInsensitive(items: string[]): string[] {
    const seen = new Set<string>();
    const out: string[] = [];
    for (let i = 0; i < items.length; i++) {
      const lower = items[i].toLowerCase();
      if (!seen.has(lower)) {
        seen.add(lower);
        out.push(items[i]);
      }
    }
    return out;
  }

  private containsIgnoreCase(list: string[], candidate: string): boolean {
    const lower = candidate.toLowerCase();
    for (let i = 0; i < list.length; i++) {
      if (list[i].toLowerCase() === lower) {
        return true;
      }
    }
    return false;
  }

  private parseTags(tags: string | null): string[] {
    if (tags === null || tags.length === 0) {
      return [];
    }
    const raw = tags.split(PrepublishingTagsViewModel.SEPARATOR);
    const out: string[] = [];
    for (let i = 0; i < raw.length; i++) {
      const trimmed = raw[i].trim();
      if (trimmed.length > 0) {
        out.push(trimmed);
      }
    }
    return out;
  }
}
