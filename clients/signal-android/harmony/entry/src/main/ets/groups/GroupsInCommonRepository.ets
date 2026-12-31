import { SignalDatabase } from '../persistence/SignalDatabase';
import { CommonGroup } from '../pages/viewmodel/GroupsInCommonPageViewModel';

export class GroupsInCommonRepository {
  static async loadGroupsInCommon(recipientId: string, selfRecipientId: string): Promise<CommonGroup[]> {
    if (recipientId.length === 0) {
      return [];
    }
    const db = SignalDatabase.get();
    const records = await db.groups.getPushGroupsContainingMember(recipientId);
    const groups: CommonGroup[] = [];
    for (const record of records) {
      if (record.memberRecipientIds.includes(selfRecipientId)) {
        groups.push({ id: record.groupRecipientId, name: record.displayName });
      }
    }
    groups.sort((a: CommonGroup, b: CommonGroup) => a.name.localeCompare(b.name));
    return groups;
  }
}