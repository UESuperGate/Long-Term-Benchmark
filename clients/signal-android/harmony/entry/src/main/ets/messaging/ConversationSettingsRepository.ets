import { SignalDatabase } from '../persistence/SignalDatabase';
import { SignalStore } from '../preferences/SignalStore';
import { CommunicationActions, CommunicationRecipient } from '../calling/CommunicationActions';
import { ConversationSettingsKindMock } from '../pages/viewmodel/ConversationSettingsPageViewModel';

export interface ConversationSettingsRouteArgs {
  recipientId?: string;
  groupId?: string;
  kind?: string;
}

export interface ConversationSettingsSnapshot {
  kind: ConversationSettingsKindMock;
  displayName: string;
  muted: boolean;
  isBlocked: boolean;
  disappearingEnabled: boolean;
  recipientId: string;
  groupId: string;
  canAddMembers: boolean;
}

export class ConversationSettingsRepository {
  async load(args: ConversationSettingsRouteArgs | undefined): Promise<ConversationSettingsSnapshot> {
    let kind = ConversationSettingsKindMock.INDIVIDUAL;
    if (args?.kind === 'group' || args?.groupId) {
      kind = ConversationSettingsKindMock.GROUP;
    } else if (args?.kind === 'note_to_self') {
      kind = ConversationSettingsKindMock.NOTE_TO_SELF;
    }
    const recipientId = args?.recipientId ?? '';
    const groupId = args?.groupId ?? '';
    let displayName = 'Unknown';
    if (kind === ConversationSettingsKindMock.GROUP && groupId.length > 0) {
      const title = await SignalDatabase.get().groups.getGroupTitle(groupId);
      displayName = title && title.length > 0 ? title : groupId;
    } else if (recipientId.length > 0) {
      displayName = await SignalDatabase.get().recipients.getDisplayName(recipientId);
    } else if (kind === ConversationSettingsKindMock.NOTE_TO_SELF) {
      displayName = 'Note to Self';
    }
    const muted = recipientId.length > 0 ?
      (await SignalDatabase.get().recipients.getRecipientMuteUntil(recipientId)) > Date.now() :
      false;
    const isBlocked = recipientId.length > 0 ?
      await SignalDatabase.get().recipients.isBlocked(recipientId) :
      false;
    const accountOk = SignalStore.get().account.isRegistered &&
      !SignalStore.get().account.isUnauthorizedReceived;
    return {
      kind,
      displayName,
      muted,
      isBlocked,
      disappearingEnabled: false,
      recipientId,
      groupId,
      canAddMembers: kind === ConversationSettingsKindMock.GROUP && accountOk,
    };
  }

  async startVoiceCall(recipientId: string, onConflict: () => void): Promise<'started' | 'conflict' | 'unregistered'> {
    const recipient: CommunicationRecipient = {
      id: recipientId,
      registered: true,
    };
    return CommunicationActions.startVoiceCall(recipient, onConflict);
  }

  async startVideoCall(recipientId: string, onConflict: () => void): Promise<'started' | 'conflict'> {
    const recipient: CommunicationRecipient = {
      id: recipientId,
      registered: true,
    };
    return CommunicationActions.startVideoCall(recipient, onConflict);
  }
}