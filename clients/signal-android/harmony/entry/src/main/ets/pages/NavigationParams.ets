export interface AppSettingsShellParams {
  selected: string;
}

export interface FindByNavParams {
  mode: string;
}

export interface SingleContactSelectionNavParams {
  blockedUserSelection: boolean;
}

export interface StickerPackPreviewNavParams {
  packId: string;
}

export interface CreateSvrPinNavParams {
  isPinChange: boolean;
}

export interface TwoFactorNameEntryNavParams {
  methodKey: string;
}

export interface AddGroupDetailsNavParams {
  recipientIds: string[];
}

export interface PaymentsRecoveryNavParams {
  isRestore: boolean;
}

export interface InternalConversationTestNavParams {
  hasWallpaper: boolean;
}

export interface AvatarSelectionShellNavParams {
  selected: string;
}

export interface GiftFlowConfirmationNavParams {
  recipientId: string;
  recipientName: string;
  recipientIsStory: boolean;
}

export interface ShareInterstitialNavParams {
  draftText: string;
  recipients: string[];
}

export interface MediaSendV3NavParams {
  mediaUris: string[];
  recipients: string[];
}

export interface PhotoAvatarUriNavParams {
  uri: string;
}

export interface PhotoEditorNavParams {
  photoAvatar: PhotoAvatarUriNavParams;
}

export interface AvatarPickerNewGroupNavParams {
  isNewGroup: boolean;
}

export interface RecipientDisappearingMessagesNavParams {
  forCreateGroup: boolean;
}

export interface ConfirmSvrPinNavParams {
  userEntry: string;
  keyboard: string;
  isPinChange: boolean;
}