export interface AppSettingsShellRouteParams {
  selected?: string;
}

export interface FindByRouteParams {
  mode: string;
}

export interface AddGroupDetailsRouteParams {
  recipientIds: string[];
}

export interface CreateSvrPinRouteParams {
  isPinChange?: boolean;
}

export interface ConfirmSvrPinRouteParams {
  userEntry: string;
  keyboard: string;
  isPinChange: boolean;
}

export interface PaymentsRecoveryRouteParams {
  isRestore: boolean;
}

export interface InternalConversationTestRouteParams {
  hasWallpaper: boolean;
}

export interface AvatarSelectionShellRouteParams {
  selected: string;
}

export interface TwoFactorNameEntryRouteParams {
  methodKey: string;
}

export interface SingleContactSelectionRouteParams {
  blockedUserSelection: boolean;
}

export interface StickerPackPreviewRouteParams {
  packId: string;
}

export interface GiftFlowConfirmationRouteParams {
  recipientId: string;
  recipientName: string;
  recipientIsStory: boolean;
}

export interface ShareInterstitialRouteParams {
  draftText: string;
  recipients: string[];
}

export interface MediaSendV3RouteParams {
  mediaUris: string[];
  recipients: string[];
}

export interface PhotoAvatarUriParams {
  uri: string;
}

export interface PhotoEditorRouteParams {
  photoAvatar: PhotoAvatarUriParams;
}

export interface AvatarPickerNewGroupRouteParams {
  isNewGroup: boolean;
}

export interface RecipientDisappearingMessagesRouteParams {
  forCreateGroup: boolean;
}