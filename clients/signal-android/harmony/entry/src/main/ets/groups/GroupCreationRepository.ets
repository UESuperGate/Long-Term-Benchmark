import { SignalDatabase } from '../persistence/SignalDatabase';
import { RecipientTable } from '../persistence/SignalDatabaseTables';

export interface SelectedMember {
  id: string;
  displayName: string;
  username: string;
}

export class GroupCreationRepository {
  static readonly MAX_MEMBERS = 1000;

  static async searchMembers(query: string): Promise<SelectedMember[]> {
    const rows = await SignalDatabase.get().recipients.searchContactsForBlock(query);
    return rows.map((row) => ({
      id: row.id,
      displayName: row.displayName,
      username: row.username,
    }));
  }

  static async resolveMembers(ids: string[]): Promise<SelectedMember[]> {
    const members: SelectedMember[] = [];
    for (const id of ids) {
      const rows = await SignalDatabase.get().recipients.searchContactsForBlock(id);
      const match = rows.find((row) => row.id === id);
      if (match !== undefined) {
        members.push({
          id: match.id,
          displayName: match.displayName,
          username: match.username,
        });
      } else {
        members.push({ id, displayName: id, username: '' });
      }
    }
    return members;
  }

  static async createGroup(name: string, memberIds: string[]): Promise<number> {
    return SignalDatabase.get().groups.createGroup(name, memberIds);
  }

  static isSameMemberGroup(memberIds: string[]): boolean {
    const unique = new Set(memberIds);
    return unique.size <= 1 && memberIds.length > 1;
  }
}