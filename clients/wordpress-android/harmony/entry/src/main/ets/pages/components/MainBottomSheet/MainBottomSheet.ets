import { BottomSheetHandleView } from './BottomSheetHandleView';
import { CompactBloggingPromptCard } from './CompactBloggingPromptCard';
import { MainActionListItemRow } from './MainActionListItemRow';
import {
  AnswerBloggingPromptItem,
  BloggingPromptAttributionKind,
  CreateActionItem,
  MainActionType,
  MainBottomSheetListItem,
  MainBottomSheetParams
} from '../../model/MainBottomSheet/MainBottomSheetModels';
import { MainBottomSheetViewModel } from '../../viewmodel/MainBottomSheetViewModel';

@ComponentV2
export struct MainBottomSheet {
  @Param sheetParams: MainBottomSheetParams | undefined = undefined;
  @Event onDismiss: () => void = () => {};
  @Event onCreateAction: (actionType: MainActionType) => void = () => {};
  @Event onAnswerPrompt: (promptId: number, attribution: BloggingPromptAttributionKind) => void = () => {};
  @Event onHelpPrompt: () => void = () => {};
  @Local private vm: MainBottomSheetViewModel = new MainBottomSheetViewModel();

  aboutToAppear(): void {
    this.vm.onDismiss = () => this.onDismiss();
    this.vm.onCreateAction = (actionType: MainActionType) => this.onCreateAction(actionType);
    this.vm.onAnswerPrompt = (promptId: number, attribution: BloggingPromptAttributionKind) => {
      this.onAnswerPrompt(promptId, attribution);
    };
    this.vm.onHelpPrompt = () => this.onHelpPrompt();
    this.vm.start(this.sheetParams);
  }

  @Builder
  private rowBuilder(item: MainBottomSheetListItem) {
    if (item.kind === 'prompt') {
      CompactBloggingPromptCard({
        item: item as AnswerBloggingPromptItem,
        onAnswer: () => this.vm.onPromptAnswerClick(item as AnswerBloggingPromptItem),
        onHelp: () => this.vm.onPromptHelpClick()
      })
    } else {
      MainActionListItemRow({
        item: item as CreateActionItem,
        onRowClick: (actionType: MainActionType) => this.vm.onCreateRowClick(actionType)
      })
    }
  }

  build() {
    Column() {
      BottomSheetHandleView()
      List() {
        ForEach(this.vm.items, (item: MainBottomSheetListItem) => {
          ListItem() { this.rowBuilder(item) }
        }, (item: MainBottomSheetListItem) => {
          if (item.kind === 'prompt') {
            const prompt = item as AnswerBloggingPromptItem;
            return `prompt-${prompt.promptId}-${prompt.isAnswered}`;
          }
          const create = item as CreateActionItem;
          return `create-${create.actionType}`;
        })
      }.width('100%')
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }
}