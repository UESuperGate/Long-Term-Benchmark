export enum ReaderLoginRequiredPendingAction {
  NONE = 0,
  OPEN_ME_TAB = 1
}

@ObservedV2
export class ReaderLoginRequiredBottomSheetViewModel {
  @Trace messageRes: Resource = $r('app.string.reader_filter_self_hosted_empty_blogs_list');
  @Trace primaryActionRes: Resource = $r('app.string.reader_filter_self_hosted_empty_sites_tags_action');
  @Trace pendingAction: ReaderLoginRequiredPendingAction = ReaderLoginRequiredPendingAction.NONE;

  onPrimaryActionTap(): void {
    this.pendingAction = ReaderLoginRequiredPendingAction.OPEN_ME_TAB;
  }

  consumePendingAction(): ReaderLoginRequiredPendingAction {
    const action = this.pendingAction;
    this.pendingAction = ReaderLoginRequiredPendingAction.NONE;
    return action;
  }
}