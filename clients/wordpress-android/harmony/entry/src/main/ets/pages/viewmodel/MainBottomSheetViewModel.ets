import {
  AnswerBloggingPromptItem,
  BloggingPromptAttributionKind,
  CreateActionItem,
  MainActionType,
  MainBottomSheetListItem,
  MainBottomSheetParams
} from '../model/MainBottomSheet/MainBottomSheetModels';

@ObservedV2
export class MainBottomSheetViewModel {
  @Trace items: MainBottomSheetListItem[] = [];

  onDismiss: () => void = () => {};
  onCreateAction: (actionType: MainActionType) => void = () => {};
  onAnswerPrompt: (promptId: number, attribution: BloggingPromptAttributionKind) => void = () => {};
  onHelpPrompt: () => void = () => {};

  private params: MainBottomSheetParams = {};

  start(params: MainBottomSheetParams | undefined): void {
    this.params = params ?? {};
    this.reloadItems();
  }

  reloadItems(): void {
    const actions: MainBottomSheetListItem[] = [];
    const showPrompt = this.params.showBloggingPrompt === true;

    if (showPrompt) {
      const promptItem: AnswerBloggingPromptItem = {
        kind: 'prompt',
        actionType: MainActionType.ANSWER_BLOGGING_PROMPT,
        promptTitle: 'Cast the movie of your life.',
        isAnswered: this.params.bloggingPromptAnswered === true,
        promptId: 1,
        attribution: this.params.bloggingPromptAttribution ?? BloggingPromptAttributionKind.NONE
      };
      actions.push(promptItem);
    }

    actions.push({
      kind: 'create',
      actionType: MainActionType.NO_ACTION,
      label: $r('app.string.my_site_bottom_sheet_title'),
      clickable: false
    });

    actions.push({
      kind: 'create',
      actionType: MainActionType.CREATE_NEW_POST,
      icon: $r('app.media.ic_posts_white_24dp'),
      label: $r('app.string.my_site_bottom_sheet_add_post'),
      clickable: true
    });

    if (this.params.canCreatePage !== false) {
      actions.push({
        kind: 'create',
        actionType: MainActionType.CREATE_NEW_PAGE,
        icon: $r('app.media.ic_pages_white_24dp'),
        label: $r('app.string.my_site_bottom_sheet_add_page'),
        clickable: true
      });
    }

    this.items = actions;
  }

  onCreateRowClick(actionType: MainActionType): void {
    if (actionType === MainActionType.NO_ACTION) {
      return;
    }
    this.onDismiss();
    this.onCreateAction(actionType);
  }

  onPromptAnswerClick(item: AnswerBloggingPromptItem): void {
    if (item.isAnswered) {
      return;
    }
    this.onDismiss();
    this.onAnswerPrompt(item.promptId, item.attribution);
  }

  onPromptHelpClick(): void {
    this.onHelpPrompt();
  }
}