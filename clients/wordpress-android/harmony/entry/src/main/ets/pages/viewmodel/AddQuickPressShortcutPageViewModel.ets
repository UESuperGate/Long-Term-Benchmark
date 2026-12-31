export interface QuickPressSite {
  id: number;
  name: string;
  url: string;
  iconUrl: string;
}

@ObservedV2
export class AddQuickPressShortcutPageViewModel {
  @Trace sites: QuickPressSite[] = [];
  // STATE-UNREAD: The shared shortcut dialog receives the selected site during integration.
  @Trace selectedIndex: number = -1;
  // STATE-UNREAD: The shared shortcut dialog is attached by the integration step.
  @Trace showShortcutDialog: boolean = false;

  setSites(sites: QuickPressSite[]): void {
    this.sites = sites;
    if (sites.length === 1) {
      this.selectSite(0);
    }
  }

  selectSite(index: number): void {
    if (index >= 0 && index < this.sites.length) {
      this.selectedIndex = index;
      // OVERLAY: AddQuickPressShortcutActivityDialog
      this.showShortcutDialog = true;
    }
  }

  // SETTER-UNUSED: The shared shortcut dialog invokes this on cancellation during integration.
  dismissDialog(): void {
    this.showShortcutDialog = false;
  }

  async pinShortcut(accountId: string, name: string): Promise<boolean> {
    if (name.trim().length === 0) {
      return false;
    }
    const persistenceModule = await import('../../persistence/WordPressRdbStore');
    await persistenceModule.wordPressRdbStore.insertQuickPressShortcut(accountId, name.trim());
    return true;
  }
}
