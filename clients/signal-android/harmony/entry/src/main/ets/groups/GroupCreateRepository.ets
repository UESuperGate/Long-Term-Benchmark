import { SignalDatabase } from '../persistence/SignalDatabase';
import { SignalStore } from '../preferences/SignalStore';

export class GroupCreateRepository {
  static async searchRecipients(query: string): Promise<Array<{ id: string; name: string }>> {
    const rows = await SignalDatabase.get().recipients.searchContactsForBlock(query);
    return rows.map((row) => ({ id: row.id, name: row.displayName }));
  }

  static async lookupRecipientByUsername(username: string): Promise<string | undefined> {
    const rows = await SignalDatabase.get().recipients.searchContactsForBlock(username);
    if (rows.length > 0) {
      return rows[0].id;
    }
    return undefined;
  }

  static async createGroup(name: string, memberIds: string[]): Promise<number> {
    const selfId = await GroupCreateRepository.ensureSelfRecipient();
    const members = new Set(memberIds);
    if (selfId.length > 0) {
      members.add(selfId);
    }
    return SignalDatabase.get().groups.createGroup(name, Array.from(members));
  }

  private static async ensureSelfRecipient(): Promise<string> {
    const profile = await SignalDatabase.get().recipients.getSelfProfile();
    if (profile !== undefined && profile['_id'] !== undefined) {
      return `${profile['_id']}`;
    }
    return '';
  }

  static getDisappearingTimerForCreateGroup(): number {
    return SignalStore.get().settings.createGroupDisappearingTimer;
  }
}