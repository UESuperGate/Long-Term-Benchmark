import { CommentFullScreenDialogBody } from './CommentFullScreenDialogBody';
import { CollapseFullScreenDialog } from './CollapseFullScreenDialog';
import { CommentFullScreenDialogContentHandlers } from '../../model/CollapseFullScreenDialog/CommentFullScreenDialogContentHandlers';
import {
  CollapseFullScreenDialogController,
  CollapseFullScreenDialogResult
} from '../../model/CollapseFullScreenDialog/CollapseFullScreenDialogTypes';

/**
 * ReaderCommentListActivity.kt:276-284 / CommentDetailFragment.java:328-337 preset:
 * title comment, send action, CommentFullScreenDialogFragment content, hide activity bar.
 */
@ComponentV2
export struct CollapseFullScreenCommentDialog {
  @Param initialReply: string = '';
  @Param initialSelectionStart: number = 0;
  @Param initialSelectionEnd: number = 0;
  @Param hint: ResourceStr = $r('app.string.reader_hint_comment_on_post');
  @Param hideHostActivityBar: boolean = true;
  @Event onCollapse: (result: CollapseFullScreenDialogResult | null) => void = () => {};
  @Event onConfirm: (result: CollapseFullScreenDialogResult | null) => void = () => {};
  @Event onDismiss: () => void = () => {};
  @Event onHostActivityBarHidden: () => void = () => {};
  @Event onHostActivityBarShown: () => void = () => {};
  @Local private reply: string = '';
  @Local private selectionStart: number = 0;
  @Local private selectionEnd: number = 0;
  aboutToAppear(): void {
    this.reply = this.initialReply;
    this.selectionStart = this.initialSelectionStart;
    this.selectionEnd = this.initialSelectionEnd;
  }

  @Builder
  private commentContent(controller: CollapseFullScreenDialogController): void {
    CommentFullScreenDialogBody({
      initialReply: this.reply,
      initialSelectionStart: this.selectionStart,
      initialSelectionEnd: this.selectionEnd,
      hint: this.hint,
      controller: controller,
      onDraftChange: (result: CollapseFullScreenDialogResult) => {
        this.reply = result.reply;
        this.selectionStart = result.selectionStart;
        this.selectionEnd = result.selectionEnd;
      }
    })
  }

  build() {
    CollapseFullScreenDialog({
      title: $r('app.string.comment'),
      actionLabel: $r('app.string.send'),
      hideHostActivityBar: this.hideHostActivityBar,
      onHostActivityBarHidden: () => {
        this.onHostActivityBarHidden();
      },
      onHostActivityBarShown: () => {
        this.onHostActivityBarShown();
      },
      onCollapse: (result: CollapseFullScreenDialogResult | null) => {
        this.onCollapse(result);
      },
      onConfirm: (result: CollapseFullScreenDialogResult | null) => {
        this.onConfirm(result);
      },
      onDismiss: () => {
        this.onDismiss();
      },
      onContentCollapse: (controller: CollapseFullScreenDialogController) => {
        return CommentFullScreenDialogContentHandlers.onCollapse(
          controller, this.reply, this.selectionStart, this.selectionEnd);
      },
      onContentConfirm: (controller: CollapseFullScreenDialogController) => {
        return CommentFullScreenDialogContentHandlers.onConfirm(
          controller, this.reply, this.selectionStart, this.selectionEnd);
      },
      content: (controller: CollapseFullScreenDialogController) => {
        this.commentContent(controller);
      }
    })
  }
}