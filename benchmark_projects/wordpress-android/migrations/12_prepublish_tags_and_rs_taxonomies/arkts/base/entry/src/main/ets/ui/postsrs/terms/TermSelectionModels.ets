export class SelectableTerm {
  id: number;
  name: string;
  level: number;
  isSelected: boolean;

  constructor(id: number, name: string, level: number, isSelected: boolean) {
    this.id = id;
    this.name = name;
    this.level = level;
    this.isSelected = isSelected;
  }
}

export class ParentOption {
  id: number;
  name: string;

  constructor(id: number, name: string) {
    this.id = id;
    this.name = name;
  }
}

export class TermSelectionUiState {
  isLoading: boolean = true;
  isSearching: boolean = false;
  isLoadingMore: boolean = false;
  canLoadMore: boolean = false;
  error: string | null = null;
  terms: SelectableTerm[] = [];
  searchQuery: string = '';
  isCreating: boolean = false;
  showAddDialog: boolean = false;
  parentOptions: ParentOption[] = [];
  isHierarchical: boolean = false;
  hasChanges: boolean = false;

  constructor(isHierarchical: boolean = false) {
    this.isHierarchical = isHierarchical;
  }
}

export class TermSelectionEvent {
  kind: 'FinishWithSelection' | 'Finish' | 'ShowSnackbar';
  selectedIds: number[];
  message: string;

  private constructor(
    kind: 'FinishWithSelection' | 'Finish' | 'ShowSnackbar',
    selectedIds: number[] = [],
    message: string = '',
  ) {
    this.kind = kind;
    this.selectedIds = selectedIds;
    this.message = message;
  }

  static finishWithSelection(selectedIds: number[]): TermSelectionEvent {
    return new TermSelectionEvent('FinishWithSelection', selectedIds, '');
  }

  static finish(): TermSelectionEvent {
    return new TermSelectionEvent('Finish', [], '');
  }

  static showSnackbar(message: string): TermSelectionEvent {
    return new TermSelectionEvent('ShowSnackbar', [], message);
  }
}
