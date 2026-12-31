// PrepublishingTagsViewModel.kt — UI state and navigation params
export class PrepublishingTagsParams {
  siteId?: number;
  // Optional dev switch: 'with-tags' shows chips from mock post; 'rich-suggestions' keeps the default site tag list
  mockScenario?: string;
}

export class PrepublishingTagsUiState {
  selectedTags: string[] = [];
  suggestions: string[] = [];

  constructor(selectedTags: string[] = [], suggestions: string[] = []) {
    this.selectedTags = selectedTags;
    this.suggestions = suggestions;
  }
}