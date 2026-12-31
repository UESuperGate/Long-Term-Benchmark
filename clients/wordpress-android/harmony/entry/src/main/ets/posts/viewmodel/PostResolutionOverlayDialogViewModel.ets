import {
  ContentItemType,
  PostResolutionConfirmationPayload,
  PostResolutionConfirmationType,
  PostResolutionContentItemModel,
  PostResolutionOverlayUiState,
  PostResolutionPostInput,
  PostResolutionType,
  contentItemTypeToConfirmation,
  formatPostResolutionDateTime,
  pickLocalModifiedIso
} from '../model/PostResolutionOverlayDialog/PostResolutionTypes';

export enum PostResolutionOverlayPendingAction {
  NONE = 'NONE',
  DISMISS = 'DISMISS',
  CONFIRMED = 'CONFIRMED'
}

@ObservedV2
export class PostResolutionOverlayDialogViewModel {
  @Trace uiState: PostResolutionOverlayUiState | null = null;
  @Trace pendingAction: PostResolutionOverlayPendingAction = PostResolutionOverlayPendingAction.NONE;
  @Trace pendingConfirmation: PostResolutionConfirmationPayload | null = null;

  private isStarted: boolean = false;
  private resolutionType: PostResolutionType = PostResolutionType.SYNC_CONFLICT;
  private post: PostResolutionPostInput = new PostResolutionPostInput();

  start(postInput: PostResolutionPostInput | undefined, resolutionType: PostResolutionType | undefined): void {
    if (this.isStarted) {
      return;
    }
    if (postInput === undefined || resolutionType === undefined) {
      this.pendingAction = PostResolutionOverlayPendingAction.DISMISS;
      return;
    }
    this.resolutionType = resolutionType;
    this.post = postInput;
    this.trackShown();
    if (resolutionType === PostResolutionType.SYNC_CONFLICT) {
      this.uiState = this.buildSyncConflictState(postInput);
    } else {
      this.uiState = this.buildAutosaveConflictState(postInput);
    }
    this.isStarted = true;
  }

  consumePendingAction(): PostResolutionOverlayPendingAction {
    const action = this.pendingAction;
    this.pendingAction = PostResolutionOverlayPendingAction.NONE;
    return action;
  }

  consumeConfirmation(): PostResolutionConfirmationPayload | null {
    const payload = this.pendingConfirmation;
    this.pendingConfirmation = null;
    return payload;
  }

  onDialogDismissed(): void {
    this.trackDismissed();
  }

  onCloseClick(): void {
    this.trackClose();
    this.pendingAction = PostResolutionOverlayPendingAction.DISMISS;
  }

  onCancelClick(): void {
    this.trackCancel();
    this.pendingAction = PostResolutionOverlayPendingAction.DISMISS;
  }

  onConfirmClick(): void {
    const current = this.uiState;
    if (current === null) {
      return;
    }
  const selected = current.selectedContentItem;
    if (selected === null) {
      return;
    }
    const confirmationType = contentItemTypeToConfirmation(selected.id);
    this.trackConfirm(confirmationType);
    this.pendingConfirmation = new PostResolutionConfirmationPayload(this.resolutionType, confirmationType);
    this.pendingAction = PostResolutionOverlayPendingAction.CONFIRMED;
  }

  onItemSelected(selectedItem: PostResolutionContentItemModel): void {
    const current = this.uiState;
    if (current === null) {
      return;
    }
    const selectedState = selectedItem.isSelected;
    const updatedContent: PostResolutionContentItemModel[] = [];
    for (let i = 0; i < current.content.length; i++) {
      const contentItem = current.content[i];
      const isSelected = selectedState && contentItem.id === selectedItem.id;
      updatedContent.push(contentItem.copyWithSelected(isSelected));
    }
    const next = new PostResolutionOverlayUiState(current.titleRes, current.bodyRes, updatedContent, selectedState);
    if (selectedState) {
      next.selectedContentItem = selectedItem;
    }
    this.uiState = next;
  }

  private buildSyncConflictState(post: PostResolutionPostInput): PostResolutionOverlayUiState {
    const bodyRes = post.isPage ?
      $r('app.string.dialog_post_conflict_body_for_page') :
      $r('app.string.dialog_post_conflict_body');
    const localIso = pickLocalModifiedIso(post);
    const remoteIso = post.remoteLastModified;
    const content: PostResolutionContentItemModel[] = [
      new PostResolutionContentItemModel(
        ContentItemType.LOCAL_DEVICE,
        $r('app.string.dialog_post_conflict_current_device'),
        formatPostResolutionDateTime(localIso),
        false
      ),
      new PostResolutionContentItemModel(
        ContentItemType.OTHER_DEVICE,
        $r('app.string.dialog_post_conflict_another_device'),
        formatPostResolutionDateTime(remoteIso),
        false
      )
    ];
    return new PostResolutionOverlayUiState($r('app.string.dialog_post_conflict_title'), bodyRes, content, false);
  }

  private buildAutosaveConflictState(post: PostResolutionPostInput): PostResolutionOverlayUiState {
    const bodyRes = post.isPage ?
      $r('app.string.dialog_post_autosave_body_for_page') :
      $r('app.string.dialog_post_autosave_body');
    const localIso = pickLocalModifiedIso(post);
    const autoIso = post.autoSaveModified;
    const content: PostResolutionContentItemModel[] = [
      new PostResolutionContentItemModel(
        ContentItemType.LOCAL_DEVICE,
        $r('app.string.dialog_post_autosave_current_device'),
        formatPostResolutionDateTime(localIso),
        false
      ),
      new PostResolutionContentItemModel(
        ContentItemType.OTHER_DEVICE,
        $r('app.string.dialog_post_autosave_another_device'),
        formatPostResolutionDateTime(autoIso),
        false
      )
    ];
    return new PostResolutionOverlayUiState($r('app.string.dialog_post_autosave_title'), bodyRes, content, false);
  }

  private trackShown(): void {
    // TODO(analytics): RESOLVE_*_SCREEN_SHOWN with page/post source.
  }

  private trackCancel(): void {
    // TODO(analytics): RESOLVE_*_CANCEL_TAPPED.
  }

  private trackClose(): void {
    // TODO(analytics): RESOLVE_*_CLOSE_TAPPED.
  }

  private trackDismissed(): void {
    // TODO(analytics): RESOLVE_*_DISMISSED.
  }

  private trackConfirm(_confirmationType: PostResolutionConfirmationType): void {
    // TODO(analytics): RESOLVE_*_CONFIRM_TAPPED with PROPERTY_CONFIRM_TYPE local_version | remote_version.
  }
}