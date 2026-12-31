import {
  ScanHistoryPageViewModel,
  ScanHistoryParams,
  ScanHistoryThreat
} from './ScanHistoryPageViewModel';

/** List tab host model — delegates to ScanHistoryPageViewModel (ScanHistoryListFragment parity). */
export type ScanHistoryTab = 'ALL' | 'FIXED' | 'IGNORED';

@ObservedV2
export class ScanHistoryListPageViewModel {
  private readonly parent: ScanHistoryPageViewModel;
  readonly tab: ScanHistoryTab;

  constructor(parent: ScanHistoryPageViewModel, tab: ScanHistoryTab) {
    this.parent = parent;
    this.tab = tab;
  }

  static tabIndex(tab: ScanHistoryTab): number {
    if (tab === 'FIXED') return 1;
    if (tab === 'IGNORED') return 2;
    return 0;
  }

  @Trace state: string = 'loading';
  @Trace items: ScanHistoryThreat[] = [];

  syncFromParent(): void {
    this.state = this.parent.state;
    const all = this.parent.filtered();
    if (this.tab === 'ALL') {
      this.items = all;
    } else if (this.tab === 'FIXED') {
      this.items = all.filter((t) => t.status === 'fixed');
    } else {
      this.items = all.filter((t) => t.status === 'ignored');
    }
  }
}

export { ScanHistoryParams, ScanHistoryThreat, ScanHistoryPageViewModel };