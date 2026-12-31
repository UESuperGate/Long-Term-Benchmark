import { systemShare } from '@kit.ShareKit';

export class MediaShareUtil {
  static async shareUri(uri: string, mimeType: string, title: string): Promise<boolean> {
    if (uri.length === 0) {
      return false;
    }
    try {
      const data: systemShare.SharedData = new systemShare.SharedData({
        utd: systemShare.UniformDataType.TEXT,
        content: uri,
        title,
      });
      const controller: systemShare.ShareController = new systemShare.ShareController(data);
      await controller.show({
        previewMode: systemShare.SharePreviewMode.DEFAULT,
        selectionMode: systemShare.SelectionMode.SINGLE,
      });
      return true;
    } catch (err) {
      console.warn(`[MediaShareUtil] share failed: ${JSON.stringify(err)}`);
      return false;
    }
  }
}