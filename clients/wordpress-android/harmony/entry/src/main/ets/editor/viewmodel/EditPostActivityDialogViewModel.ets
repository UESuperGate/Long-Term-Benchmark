import resourceManager from '@ohos.resourceManager';

/** Resolves confirm-email copy for dialog:EditPostActivity@2233 (EditPostActivity.kt / GutenbergKitActivity.kt). */
@ObservedV2
export class EditPostActivityDialogViewModel {
  @Trace messageText: string = '';

  start(accountEmail: string, resourceManager: resourceManager.ResourceManager | undefined): void {
    if (resourceManager === undefined) {
      this.messageText = '';
      return;
    }
    if (accountEmail.length === 0) {
      this.messageText = resourceManager.getStringSync($r('app.string.editor_confirm_email_prompt_message').id);
      return;
    }
    const format =
      resourceManager.getStringSync($r('app.string.editor_confirm_email_prompt_message_with_email').id);
    this.messageText = format.replace('%s', accountEmail);
  }
}