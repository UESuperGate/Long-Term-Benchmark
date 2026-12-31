import {
  DetailListPreferenceDialogPendingAction
} from '../model/DetailListPreferenceDialog/DetailListPreferenceDialogTypes';

/** State for DetailListPreference.showDialog (DetailListPreference.java:83-166). */
@ObservedV2
export class DetailListPreferenceDialogViewModel {
  @Trace labels: string[] = [];
  @Trace details: string[] = [];
  @Trace values: string[] = [];
  @Trace selectedIndex: number = -1;
  @Trace pendingAction: DetailListPreferenceDialogPendingAction = DetailListPreferenceDialogPendingAction.NONE;
  @Trace confirmedValue: string = '';

  private startingValue: string = '';

  init(labels: string[], values: string[], details: string[], selectedValue: string): void {
    this.labels = DetailListPreferenceDialogViewModel.copyStringArray(labels);
    this.values = DetailListPreferenceDialogViewModel.copyStringArray(values);
    this.details = DetailListPreferenceDialogViewModel.normalizeDetails(details, labels.length);
    this.startingValue = selectedValue;
    this.selectedIndex = DetailListPreferenceDialogViewModel.findIndexOfValue(values, selectedValue);
    this.pendingAction = DetailListPreferenceDialogPendingAction.NONE;
    this.confirmedValue = '';
  }

  consumePendingAction(): DetailListPreferenceDialogPendingAction {
    const action = this.pendingAction;
    this.pendingAction = DetailListPreferenceDialogPendingAction.NONE;
    return action;
  }

  selectIndex(index: number): void {
    if (index < 0 || index >= this.labels.length) {
      return;
    }
    this.selectedIndex = index;
  }

  onCancelPressed(): void {
    this.pendingAction = DetailListPreferenceDialogPendingAction.DISMISS;
  }

  onOkPressed(): void {
    const index = this.selectedIndex;
    if (this.values.length === 0 || index < 0 || index >= this.values.length) {
      this.pendingAction = DetailListPreferenceDialogPendingAction.DISMISS;
      return;
    }
    this.confirmedValue = this.values[index];
    this.pendingAction = DetailListPreferenceDialogPendingAction.CONFIRMED;
  }

  detailVisibleAt(index: number): boolean {
    if (index < 0 || index >= this.details.length) {
      return false;
    }
    return this.details[index].length > 0;
  }

  detailTextAt(index: number): string {
    if (index < 0 || index >= this.details.length) {
      return '';
    }
    return this.details[index];
  }

  private static copyStringArray(source: string[]): string[] {
    const copy: string[] = [];
    for (let i = 0; i < source.length; i++) {
      copy.push(source[i]);
    }
    return copy;
  }

  private static normalizeDetails(details: string[], entryCount: number): string[] {
    const count = entryCount > 0 ? entryCount : 1;
    if (details.length === 0) {
      const empty: string[] = [];
      for (let i = 0; i < count; i++) {
        empty.push('');
      }
      return empty;
    }
    const normalized: string[] = [];
    for (let i = 0; i < count; i++) {
      if (i < details.length) {
        normalized.push(details[i]);
      } else {
        normalized.push('');
      }
    }
    return normalized;
  }

  static findIndexOfValue(values: string[], value: string): number {
    for (let i = 0; i < values.length; i++) {
      if (values[i] === value) {
        return i;
      }
    }
    return -1;
  }
}