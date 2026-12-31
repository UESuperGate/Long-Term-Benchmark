import {
  EditShareMessageParams,
  EditShareMessageResult,
  PostSocialConnectionModel,
  PrepublishingSocialUiPhase
} from '../model/PrepublishingSocialPage/PrepublishingSocialModels';

// PrepublishingSocialFragment.kt + EditorJetpackSocialViewModel (shared with prepublishing sheet)
@ObservedV2
export class PrepublishingSocialPageViewModel {
  @Trace uiPhase: PrepublishingSocialUiPhase = 'loading';
  @Trace connections: PostSocialConnectionModel[] = [];
  @Trace shareMessage: string = '';
  @Trace isShareMessageEnabled: boolean = true;
  @Trace showShareLimitUi: boolean = true;
  @Trace shareLimitDescription: string = '';
  @Trace isLowOnShares: boolean = false;

  onNavigateBack: () => void = () => {};
  onOpenEditShareMessage: (params: EditShareMessageParams) => void = () => {};
  onOpenSubscribeJetpackSocial: () => void = () => {};

  private isStarted: boolean = false;
  // TODO(data-layer): sharesRemaining and selected count from ShareLimit.Enabled + connections.
  private sharesRemaining: number = 27;
  private selectedConnectionsSize: number = 1;

  start(): void {
    if (this.isStarted) {
      return;
    }
    this.isStarted = true;
  }

  onPageShown(): void {
    if (this.uiPhase === 'loaded') {
      return;
    }
    // TODO(data-layer): observe EditorJetpackSocialViewModel.jetpackSocialUiState; fragment only binds Loaded.
    this.loadMockLoadedState();
  }

  onBackButtonClick(): void {
    // PrepublishingToolbarBinding.init -> parentViewModel.onBackClicked()
    this.onNavigateBack();
  }

  onShareMessageRowClick(): void {
    if (!this.isShareMessageEnabled) {
      return;
    }
    const params: EditShareMessageParams = { EXTRA_SOCIAL_SHARE_MESSAGE: this.shareMessage };
    this.onOpenEditShareMessage(params);
  }

  onSubscribeButtonClick(): void {
    // EditorJetpackSocialViewModel.onJetpackSocialSubscribeClick
    this.onOpenSubscribeJetpackSocial();
  }

  onConnectionSharingChange(connectionId: number, enabled: boolean): void {
    const draft: PostSocialConnectionModel[] = [];
    for (let index = 0; index < this.connections.length; index++) {
      const item = this.connections[index];
      const sharing = item.connectionId === connectionId ? enabled : item.isSharingEnabled;
      draft.push(new PostSocialConnectionModel(
        item.connectionId,
        item.externalName,
        item.icon,
        sharing,
        true
      ));
    }
    let selected = 0;
    for (let i = 0; i < draft.length; i++) {
      if (draft[i].isSharingEnabled) {
        selected = selected + 1;
      }
    }
    this.selectedConnectionsSize = selected;
    const remapped: PostSocialConnectionModel[] = [];
    for (let j = 0; j < draft.length; j++) {
      const row = draft[j];
      remapped.push(new PostSocialConnectionModel(
        row.connectionId,
        row.externalName,
        row.icon,
        row.isSharingEnabled,
        this.computeRowEnabled(row.isSharingEnabled, selected)
      ));
    }
    this.connections = remapped;
    this.shareLimitDescription = this.formatSharesRemainingDescription();
    this.isLowOnShares = this.sharesRemaining <= 3;
  }

  applyShareMessageResult(result: EditShareMessageResult | undefined): void {
    if (result === undefined) {
      return;
    }
    this.shareMessage = result.resultUpdatedShareMessage;
  }

  // PrepublishingSocialScreen.kt:41-44 subscribeButtonLabel uppercased in mapper
  subscribeButtonLabel(): Resource {
    return $r('app.string.post_settings_jetpack_social_subscribe_share_more');
  }

  private loadMockLoadedState(): void {
    const tumblr = new PostSocialConnectionModel(
      0,
      'My blog',
      $r('app.media.ic_social_tumblr'),
      true,
      true
    );
    const linkedIn = new PostSocialConnectionModel(
      1,
      'My Profile',
      $r('app.media.ic_social_linkedin'),
      false,
      true
    );
    this.connections = [tumblr, linkedIn];
    this.selectedConnectionsSize = 1;
    this.shareMessage = '5 Chicken Recipes that you have to try on the grill this summer';
    this.isShareMessageEnabled = true;
    this.showShareLimitUi = true;
    this.shareLimitDescription = this.formatSharesRemainingDescription();
    this.isLowOnShares = false;
    this.uiPhase = 'loaded';
  }

  private computeRowEnabled(isSharingEnabled: boolean, selectedCount: number): boolean {
    if (this.sharesRemaining <= 0) {
      return false;
    }
    if (!isSharingEnabled) {
      return this.sharesRemaining > selectedCount;
    }
    return this.sharesRemaining > 0;
  }

  private formatSharesRemainingDescription(): string {
    // TODO(data-layer): use plural resources jetpack_social_social_shares_remaining / _one
    if (this.sharesRemaining === 1) {
      return '1/30 social shares remaining';
    }
    return `${this.sharesRemaining}/30 social shares remaining`;
  }
}