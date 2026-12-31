import { AppDependencies } from '../account/AppDependencies';
import { BlockedRecipient } from '../pages/model/BlockedUsersPage2/BlockedRecipient';
import { BlockedRecipientRow, RecipientTable } from '../persistence/SignalDatabaseTables';
import { SignalDatabase } from '../persistence/SignalDatabase';
import { SignalStore } from '../preferences/SignalStore';

export class BlockedUsersRepository {
  private static formatBlockedAt(ms: number): string {
    if (ms <= 0) {
      return '';
    }
    return new Date(ms).toLocaleDateString();
  }

  static mapRow(row: BlockedRecipientRow): BlockedRecipient {
    return {
      id: row.id,
      displayName: row.displayName,
      username: row.username.length > 0 ? `@${row.username}` : '',
      blockedAtLabel: BlockedUsersRepository.formatBlockedAt(row.blockedAtMs),
      isGroup: row.isGroup,
    };
  }

  static async loadBlocked(): Promise<BlockedRecipient[]> {
    return BlockedUsersRepository.listBlocked()
  }

  static async listBlocked(): Promise<BlockedRecipient[]> {
    const rows = await SignalDatabase.get().recipients.listBlockedRecipients();
    return rows.map((row) => BlockedUsersRepository.mapRow(row));
  }

  static async searchContacts(query: string): Promise<BlockedRecipient[]> {
    const rows = await SignalDatabase.get().recipients.searchContactsForBlock(query);
    return rows.map((row) => BlockedUsersRepository.mapRow(row));
  }

  static async unblock(recipientId: string): Promise<void> {
    await SignalDatabase.get().recipients.unblockRecipient(recipientId);
    AppDependencies.getDatabaseObserver().notifyRecipientChanged();
  }

  static async block(recipientId: string): Promise<void> {
    await SignalDatabase.get().recipients.blockRecipient(recipientId);
    AppDependencies.getDatabaseObserver().notifyRecipientChanged();
  }

  static async getSelfRecipientId(): Promise<string | undefined> {
    const profile = await SignalDatabase.get().recipients.getSelfProfile();
    if (profile === undefined) {
      return undefined;
    }
    const id = profile['_id'];
    return id !== undefined ? `${id}` : undefined;
  }

  static registerObserver(onChange: () => void): () => void {
    return AppDependencies.getDatabaseObserver().addRecipientListener(onChange);
  }
}