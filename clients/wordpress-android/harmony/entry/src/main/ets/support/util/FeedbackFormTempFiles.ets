import { fileIo as fs } from '@kit.CoreFileKit';
import { common } from '@kit.AbilityKit';
import { FeedbackFormAttachment } from '../model/FeedbackForm/FeedbackFormTypes';
import { AppLog } from '../logging/AppLog';
import { AppLogTag } from '../logging/AppLogTag';

export class FeedbackFormTempFiles {
  static async materialize(
    context: common.UIAbilityContext,
    attachments: FeedbackFormAttachment[]
  ): Promise<string[]> {
    const paths: string[] = [];
    const cacheDir = context.cacheDir;
    for (let i = 0; i < attachments.length; i++) {
      const item = attachments[i];
      const path = await FeedbackFormTempFiles.copyOne(cacheDir, item.uri);
      if (path !== undefined) {
        paths.push(path);
      } else {
        AppLog.e(AppLogTag.SUPPORT, `Failed to copy attachment to temp file: ${item.uri}`);
      }
    }
    return paths;
  }

  static deleteAll(paths: string[]): void {
    for (let i = 0; i < paths.length; i++) {
      try {
        if (fs.accessSync(paths[i])) {
          fs.unlinkSync(paths[i]);
        }
      } catch (_e) {
        AppLog.e(AppLogTag.SUPPORT, 'Failed to delete temp file');
      }
    }
  }

  private static async copyOne(cacheDir: string, uri: string): Promise<string | undefined> {
    try {
      const base = FeedbackFormTempFiles.baseName(uri);
      const ext = FeedbackFormTempFiles.extension(uri);
      const suffix = ext.length > 0 ? ext : '.tmp';
      const target = `${cacheDir}/wpa_${base}${suffix}`;
      const src = fs.openSync(uri, fs.OpenMode.READ_ONLY);
      const dest = fs.openSync(target, fs.OpenMode.READ_WRITE | fs.OpenMode.CREATE);
      try {
        fs.copyFileSync(src.fd, dest.fd);
      } finally {
        fs.closeSync(src);
        fs.closeSync(dest);
      }
      return target;
    } catch (_e) {
      return undefined;
    }
  }

  private static baseName(uri: string): string {
    const slash = uri.lastIndexOf('/');
    const raw = slash >= 0 ? uri.substring(slash + 1) : uri;
    const dot = raw.lastIndexOf('.');
    if (dot > 0) {
      return raw.substring(0, dot);
    }
    return raw.length > 0 ? raw : 'attachment';
  }

  private static extension(uri: string): string {
    const slash = uri.lastIndexOf('/');
    const raw = slash >= 0 ? uri.substring(slash + 1) : uri;
    const dot = raw.lastIndexOf('.');
    if (dot >= 0 && dot < raw.length - 1) {
      return raw.substring(dot);
    }
    return '';
  }
}