// EditorJetpackSocialViewModel.kt, EditPostJetpackSocialConnectionsList.kt, PostSocialConnection.kt
export class PostSocialConnectionModel {
  connectionId: number;
  externalName: string;
  icon: Resource;
  isSharingEnabled: boolean;
  // Row + switch enabled (mapper enabled field in EditPostPublishSettingsJetpackSocialUiStateMapper.kt:40-44)
  rowEnabled: boolean;

  constructor(
    connectionId: number,
    externalName: string,
    icon: Resource,
    isSharingEnabled: boolean,
    rowEnabled: boolean
  ) {
    this.connectionId = connectionId;
    this.externalName = externalName;
    this.icon = icon;
    this.isSharingEnabled = isSharingEnabled;
    this.rowEnabled = rowEnabled;
  }
}

export interface EditShareMessageParams {
  EXTRA_SOCIAL_SHARE_MESSAGE: string;
}

export interface EditShareMessageResult {
  resultUpdatedShareMessage: string;
}

export type PrepublishingSocialUiPhase = 'loading' | 'loaded';