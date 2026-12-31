import {
  CollapseFullScreenDialogController,
  CollapseFullScreenDialogResult
} from '../../model/CollapseFullScreenDialog/CollapseFullScreenDialogTypes';

/**
 * CommentFullScreenDialogFragment content (comment_dialog_fragment.xml) without the shell toolbar.
 */
@ComponentV2
export struct CommentFullScreenDialogBody {
  @Param initialReply: string = '';
  @Param initialSelectionStart: number = 0;
  @Param initialSelectionEnd: number = 0;
  @Param hint: ResourceStr = $r('app.string.reader_hint_comment_on_post');
  @Param controller: CollapseFullScreenDialogController | null = null;
  @Event onDraftChange: (result: CollapseFullScreenDialogResult) => void = () => {};
  @Local private reply: string = '';
  @Local private selectionStart: number = 0;
  @Local private selectionEnd: number = 0;
  private textController: TextAreaController = new TextAreaController();

  aboutToAppear(): void {
    this.reply = this.initialReply;
    this.selectionStart = Math.max(0, Math.min(this.initialSelectionStart, this.reply.length));
    this.selectionEnd = Math.max(this.selectionStart, Math.min(this.initialSelectionEnd, this.reply.length));
    this.syncConfirmEnabled();
  }

  private buildResult(): CollapseFullScreenDialogResult {
    const payload: CollapseFullScreenDialogResult = new CollapseFullScreenDialogResult();
    payload.reply = this.reply;
    payload.selectionStart = this.selectionStart;
    payload.selectionEnd = this.selectionEnd;
    return payload;
  }

  private syncConfirmEnabled(): void {
    if (this.controller !== null) {
      this.controller.setConfirmEnabled(this.reply.trim().length > 0);
    }
    this.onDraftChange(this.buildResult());
  }

  private submitIfEnabled(): void {
    if (this.reply.trim().length > 0 && this.controller !== null) {
      this.controller.confirm(this.buildResult());
    }
  }

  build() {
    Scroll() {
      TextArea({
        text: this.reply,
        placeholder: this.hint,
        controller: this.textController
      })
        .width('100%')
        .backgroundColor(Color.Transparent)
        .textAlign(TextAlign.Start)
        .onChange((value: string) => {
          this.reply = value;
          this.syncConfirmEnabled();
        })
        .onTextSelectionChange((start: number, end: number) => {
          this.selectionStart = start;
          this.selectionEnd = end;
          this.onDraftChange(this.buildResult());
        })
        .enterKeyType(EnterKeyType.Send)
        .onSubmit(() => {
          this.submitIfEnabled();
        })
    }
    .width('100%')
    .height('100%')
    .align(Alignment.TopStart)
    .clipContent(ContentClipMode.SAFE_AREA)
    .padding($r('app.float.margin_extra_large'))
    .scrollBar(BarState.Auto)
  }
}