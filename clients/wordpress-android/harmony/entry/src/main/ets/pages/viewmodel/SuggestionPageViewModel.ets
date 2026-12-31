export interface SuggestionItem {
  value: string;
  displayValue: string;
  avatarUrl: string;
}

export interface SuggestionPageParams {
  INTENT_KEY_SITE_MODEL?: object;
  INTENT_KEY_SUGGESTION_TYPE?: string;
  suggestions?: SuggestionItem[];
  connected?: boolean;
  loading?: boolean;
  fetchError?: boolean;
  supportsSuggestions?: boolean;
}

@ObservedV2
export class SuggestionPageViewModel {
  @Trace input: string = '@';
  @Trace prefix: string = '@';
  @Trace items: SuggestionItem[] = [];
  @Trace connected: boolean = true;
  @Trace loading: boolean = true;
  @Trace fetchError: boolean = false;
  @Trace invalidAttempt: boolean = false;

  initialize(params: SuggestionPageParams): void {
    this.prefix = params.INTENT_KEY_SUGGESTION_TYPE === 'XPosts' ? '+' : '@';
    this.input = this.prefix;
    this.items = params.suggestions ?? [];
    this.connected = params.connected ?? true;
    this.loading = params.loading ?? true;
    this.fetchError = params.fetchError ?? false;
  }

  filtered(): SuggestionItem[] {
    const query = this.input.substring(1).toLocaleLowerCase();
    if (!query) { return this.items; }
    return this.items.filter((item: SuggestionItem) => {
      const name = item.displayValue.toLocaleLowerCase();
      return item.value.toLocaleLowerCase().startsWith(query) || name.startsWith(query) ||
        name.indexOf(' ' + query) >= 0;
    });
  }
}
