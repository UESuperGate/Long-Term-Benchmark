import { common } from '@kit.AbilityKit';
import { uniformTypeDescriptor } from '@kit.ArkData';
import { fileUri } from '@kit.CoreFileKit';
import { systemShare } from '@kit.ShareKit';
import fs from '@ohos.file.fs';

export const SHARED_LOGS_DIR = 'shared_logs';

export class LogShareHelper {
  static getSharedLogsDirectory(context: common.Context): string {
  const dir = `${context.cacheDir}/${SHARED_LOGS_DIR}`;
  try {
    fs.accessSync(dir);
  } catch (_e) {
    fs.mkdirSync(dir, true);
  }
    return dir;
  }

  static copyLogToShareCache(context: common.Context, sourcePath: string, fileName: string): string {
    const cacheDir = LogShareHelper.getSharedLogsDirectory(context);
    const dest = `${cacheDir}/${fileName}`;
    try {
      try {
        fs.unlinkSync(dest);
      } catch (_e) {
      }
      fs.copyFileSync(sourcePath, dest);
    } catch (_e) {
      throw new Error('copy_failed');
    }
    return dest;
  }

  static async shareLogFile(context: common.UIAbilityContext, cachedPath: string, subject: string): Promise<void> {
    const uri = fileUri.getUriFromPath(cachedPath);
    const data = new systemShare.SharedData({
      utd: uniformTypeDescriptor.UniformDataType.FILE,
      uri: uri,
      title: subject
    });
    const controller = new systemShare.ShareController(data);
    await controller.show(context, {
      selectionMode: systemShare.SelectionMode.SINGLE,
      previewMode: systemShare.SharePreviewMode.DEFAULT
    });
  }

  static cleanupSharedLogsCache(context: common.Context): void {
    const cacheDir = `${context.cacheDir}/${SHARED_LOGS_DIR}`;
    try {
      fs.accessSync(cacheDir);
    } catch (_e) {
      return;
    }
    const names = fs.listFileSync(cacheDir);
    for (let i = 0; i < names.length; i++) {
      try {
        fs.unlinkSync(`${cacheDir}/${names[i]}`);
      } catch (_e) {
      }
    }
  }
}