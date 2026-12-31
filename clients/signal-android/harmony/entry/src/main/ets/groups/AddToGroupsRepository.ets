import { SignalDatabase } from '../persistence/SignalDatabase';
import { GroupRow } from '../persistence/SignalDatabaseTables';
import { SignalHttpClient } from '../transport/SignalHttpClient';
import { AppDependencies } from '../account/AppDependencies';
import { NetworkResult, Success } from '../transport/NetworkResult';

export interface AddMemberSuccessResult {
  kind: 'success';
  contactName: string;
  groupTitle: string;
}

export interface AddMemberInvitedResult {
  kind: 'invited';
  contactName: string;
}

export interface AddMemberLegacyNoPhoneResult {
  kind: 'legacy_no_phone';
}

export interface AddMemberFailureResult {
  kind: 'failure';
  message: Resource | string;
}

export type AddMemberResult =
  | AddMemberSuccessResult
  | AddMemberInvitedResult
  | AddMemberLegacyNoPhoneResult
  | AddMemberFailureResult;

export class AddToGroupsRepository {
  async listActiveGroups(): Promise<GroupRow[]> {
    return SignalDatabase.get().groups.listActiveGroups();
  }

  async resolveRecipientName(recipientId: string): Promise<string> {
    try {
      const result = await SignalDatabase.get().recipients.getDisplayName(recipientId);
      return result.length > 0 ? result : recipientId;
    } catch (_err) {
      return recipientId;
    }
  }

  recipientHasE164(recipientId: string): boolean {
    return recipientId.includes('+') || /^\d{5,}$/.test(recipientId);
  }

  isV2Group(groupId: string): boolean {
    return groupId.length >= 16;
  }

  async addMember(recipientId: string, groupId: string, groupTitle: string): Promise<AddMemberResult> {
    const contactName = await this.resolveRecipientName(recipientId);
    if (!this.isV2Group(groupId) && !this.recipientHasE164(recipientId)) {
      const legacy: AddMemberLegacyNoPhoneResult = { kind: 'legacy_no_phone' };
      return legacy;
    }
    const client = new SignalHttpClient(AppDependencies.getAppVersion());
    const path = `https://chat.signal.org/v1/groups/${groupId}/members`;
    const result = await client.postJson(path, { members: [recipientId] });
    if (result instanceof Success) {
      const body = result.getOrThrow();
      if (body.includes('invited') || body.includes('INVITE')) {
        const invited: AddMemberInvitedResult = { kind: 'invited', contactName };
        return invited;
      }
      const success: AddMemberSuccessResult = { kind: 'success', contactName, groupTitle };
      return success;
    }
    const failureErr = result.getFailureOrThrow();
    const failureBody = failureErr.message.length > 0 ? failureErr.message : 'failed';
    if (failureBody.includes('network') || failureBody.includes('timeout')) {
      const failure: AddMemberFailureResult = {
        kind: 'failure',
        message: $r('app.string.GroupErrors__failed_to_update_the_group_due_to_a_network_error_please_retry_later'),
      };
      return failure;
    }
    if (failureBody.includes('403') || failureBody.includes('rights')) {
      const failure: AddMemberFailureResult = {
        kind: 'failure',
        message: $r('app.string.GroupErrors__you_dont_have_the_rights_to_do_this'),
      };
      return failure;
    }
    const failure: AddMemberFailureResult = {
      kind: 'failure',
      message: $r('app.string.GroupErrors__failed_to_update_the_group'),
    };
    return failure;
  }
}