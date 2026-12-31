import { usernameChangeRepository } from '../service/UsernameChangeRepository';
import { NavigationResultBus } from '../service/NavigationResultBus';
import { accountLocalStore } from '../../persistence/AccountLocalStore';

@ObservedV2
export class SettingsUsernameChangerPageViewModel {
  @Trace original: string = '';
  @Trace displayName: string = '';
  @Trace selected: string = '';
  @Trace query: string = '';
  @Trace suggestions: string[] = [];
  @Trace loading: boolean = false;
  @Trace confirmation: string = '';
  @Trace saving: boolean = false;
  @Trace error: string = '';
  @Trace inputError: string = '';
  private timer: number = -1;

  initialize(username: string, displayName: string): void {
    this.original = username;
    this.displayName = displayName.length > 0 ? displayName : username;
    this.selected = username;
    void this.runSuggestionQuery(this.displayName.replace(/\s/g, '').toLowerCase());
  }

  changed(): boolean { return this.selected !== this.original; }

  updateQuery(value: string): void {
    this.query = value.replace(/[^a-zA-Z0-9]/g, '');
    if (this.timer !== -1) { clearTimeout(this.timer); this.timer = -1; }
    if (!this.query.trim()) { this.loading = false; this.inputError = ''; return; }
    this.loading = true;
    this.timer = setTimeout(() => {
      void this.runSuggestionQuery(this.query);
      this.timer = -1;
    }, 1000);
  }

  private async runSuggestionQuery(term: string): Promise<void> {
    if (term.length === 0) {
      this.loading = false;
      return;
    }
    try {
      const raw = await usernameChangeRepository.fetchSuggestions(term);
      const deduped = raw.filter((item) => item !== this.selected && item !== this.original);
      this.suggestions = [this.selected || this.original, ...deduped].filter((item) => item.length > 0);
      this.inputError = this.suggestions.length === 0 ? 'no_suggestions' : '';
    } catch (_e) {
      this.error = 'suggestions_failed';
    } finally {
      this.loading = false;
    }
  }

  select(name: string): void { this.selected = name; }

  canSave(): boolean {
    return this.selected.length > 0 && this.selected !== this.original;
  }

  canConfirm(): boolean {
    return this.confirmation === this.selected;
  }

  async save(): Promise<boolean> {
    this.saving = true;
    this.error = '';
    try {
      const saved = await usernameChangeRepository.saveUsername(this.selected);
      const account = await accountLocalStore.load();
      account.userName = saved;
      await accountLocalStore.save(account);
      NavigationResultBus.setUsernameResult(saved);
      return true;
    } catch (_e) {
      this.error = 'save_failed';
      return false;
    } finally {
      this.saving = false;
    }
  }

  dispose(): void { if (this.timer !== -1) { clearTimeout(this.timer); this.timer = -1; } }
}