import { common } from '@kit.AbilityKit';
import { uniformTypeDescriptor } from '@kit.ArkData';
import { systemShare } from '@kit.ShareKit';
import { promptAction } from '@kit.ArkUI';

/**
 * InviteActions.kt:22 — system text share chooser for invite copy.
 */
export class InviteActions {
  static async inviteUserToSignal(
    context: common.UIAbilityContext,
    inviteText: string,
    chooserTitle: string,
    noAppMessage: ResourceStr,
  ): Promise<void> {
    try {
      const shareData: systemShare.SharedData = new systemShare.SharedData({
        utd: uniformTypeDescriptor.UniformDataType.PLAIN_TEXT,
        content: inviteText,
        title: chooserTitle,
      });
      const controller: systemShare.ShareController = new systemShare.ShareController(shareData);
      await controller.show(context, {
        selectionMode: systemShare.SelectionMode.SINGLE,
        previewMode: systemShare.SharePreviewMode.DEFAULT,
      });
    } catch (_err) {
      promptAction.showToast({ message: noAppMessage, duration: 4000 });
    }
  }
}