export enum ConversationSettingsKindMock {
  INDIVIDUAL = 0,
  GROUP = 1,
  NOTE_TO_SELF = 2
}

@ObservedV2
export class ConversationSettingsPageViewModel {
  // TODO(data-layer): Derive from navigation args (recipient_id, group_id, kind).
  @Trace kind: ConversationSettingsKindMock = ConversationSettingsKindMock.INDIVIDUAL
  @Trace displayName: string = 'Alice'
  @Trace muted: boolean = false
  @Trace isBlocked: boolean = false
  @Trace disappearingEnabled: boolean = false
}