import { SignalDatabase } from '../persistence/SignalDatabase';
import { AppDependencies } from '../account/AppDependencies';

export interface SelectionLimits {
  recommended: number;
  hard: number;
}

export interface AddMembersRouteArgs {
  group_id?: string;
  selection_limits?: SelectionLimits;
  preselected_recipients?: string[];
}

export interface ContactPickRow {
  id: string;
  displayName: string;
  e164: string;
  selected: boolean;
  isExisting: boolean;
}

export type AddMembersUserMessage =
  | { kind: 'confirm'; recipientIds: string[]; groupTitle: string }
  | { kind: 'legacy_block' }
  | { kind: 'lookup_failed'; reason: 'network' | 'not_registered' }
  | { kind: 'recommended_limit' }
  | { kind: 'hard_limit' };

export class AddMembersCoordinator {
  private groupId: string = '';
  private groupTitle: string = 'Unknown';
  private isLegacyGroup: boolean = false;
  private limits: SelectionLimits = { recommended: 150, hard: 1000 };
  private existingIds: Set<string> = new Set();
  private newSelectionIds: string[] = [];
  private pendingFromFindBy: string[] = [];

  async init(args: AddMembersRouteArgs | undefined): Promise<boolean> {
    this.groupId = args?.group_id ?? '';
    if (this.groupId.length === 0) {
      return false;
    }
    const exists = await SignalDatabase.get().groups.requireGroupExists(this.groupId);
    if (!exists) {
      return false;
    }
    this.groupTitle = await SignalDatabase.get().groups.getGroupTitle(this.groupId) ?? 'Unknown';
    this.isLegacyGroup = await SignalDatabase.get().groups.isLegacyGroup(this.groupId);
    if (args?.selection_limits) {
      this.limits = args.selection_limits;
    }
    this.existingIds = new Set(args?.preselected_recipients ?? []);
    return true;
  }

  totalMemberCount(): number {
    return this.existingIds.size + this.newSelectionIds.length + 1;
  }

  isDoneEnabled(): boolean {
    return this.newSelectionIds.length > 0;
  }

  async listContacts(query: string): Promise<ContactPickRow[]> {
    const rows = await SignalDatabase.get().recipients.listPushRecipients(query);
    return rows.map((row) => ({
      id: row.id,
      displayName: row.displayName,
      e164: row.e164,
      selected: this.existingIds.has(row.id) || this.newSelectionIds.includes(row.id),
      isExisting: this.existingIds.has(row.id),
    }));
  }

  async toggleSelection(contactId: string, hasE164: boolean): Promise<AddMembersUserMessage | null> {
    if (this.existingIds.has(contactId)) {
      return null;
    }
    if (this.isLegacyGroup && !hasE164) {
      return { kind: 'legacy_block' };
    }
    const idx = this.newSelectionIds.indexOf(contactId);
    if (idx >= 0) {
      this.newSelectionIds.splice(idx, 1);
      return null;
    }
    const total = this.totalMemberCount();
    if (total + 1 > this.limits.hard) {
      return { kind: 'hard_limit' };
    }
    this.newSelectionIds.push(contactId);
    if (total + 1 === this.limits.recommended) {
      return { kind: 'recommended_limit' };
    }
    return null;
  }

  mergePendingFindBy(id: string): void {
    if (id.length > 0) {
      this.pendingFromFindBy.push(id);
    }
  }

  consumePending(): void {
    for (const id of this.pendingFromFindBy) {
      if (!this.newSelectionIds.includes(id) && !this.existingIds.has(id)) {
        this.newSelectionIds.push(id);
      }
    }
    this.pendingFromFindBy = [];
  }

  buildConfirmMessage(): AddMembersUserMessage {
    return {
      kind: 'confirm',
      recipientIds: [...this.newSelectionIds],
      groupTitle: this.groupTitle,
    };
  }

  async lookupPhoneE164(e164: string): Promise<AddMembersUserMessage | null> {
    try {
      const network = AppDependencies.getSignalServiceNetworkAccess().getHttpClient();
      const result = await network.getText(`https://chat.signal.org/v1/accounts/phone/${e164}`);
      if (!result.isSuccess()) {
        throw new Error('lookup failed');
      }
      return null;
    } catch (_e) {
      return { kind: 'lookup_failed', reason: 'network' };
    }
  }
}