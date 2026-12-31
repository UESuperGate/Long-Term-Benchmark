import {
  CollapseFullScreenDialogController,
  CollapseFullScreenDialogResult
} from './CollapseFullScreenDialogTypes';

/** Mirrors CommentFullScreenDialogFragment.kt onCollapseClicked / onConfirmClicked. */
export class CommentFullScreenDialogContentHandlers {
  static buildResult(reply: string, selectionStart: number, selectionEnd: number): CollapseFullScreenDialogResult {
    const payload: CollapseFullScreenDialogResult = new CollapseFullScreenDialogResult();
    payload.reply = reply;
    payload.selectionStart = selectionStart;
    payload.selectionEnd = selectionEnd;
    return payload;
  }

  static onCollapse(
    controller: CollapseFullScreenDialogController,
    reply: string,
    selectionStart: number,
    selectionEnd: number
  ): boolean {
    controller.collapse(CommentFullScreenDialogContentHandlers.buildResult(reply, selectionStart, selectionEnd));
    return true;
  }

  static onConfirm(
    controller: CollapseFullScreenDialogController,
    reply: string,
    selectionStart: number,
    selectionEnd: number
  ): boolean {
    controller.confirm(CommentFullScreenDialogContentHandlers.buildResult(reply, selectionStart, selectionEnd));
    return true;
  }
}