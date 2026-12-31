import { fileIo as fs } from '@kit.CoreFileKit';
import { common } from '@kit.AbilityKit';
import { ShareMediaMimeUtils } from './ShareMediaMimeUtils';

export interface ShareImportResult {
  localUris: string[];
  anyFailed: boolean;
}

export class ShareIntentMediaImporter {
  static async importUris(
    context: common.UIAbilityContext,
    uris: string[],
    mimeTypes: (string | undefined)[]
  ): Promise<ShareImportResult> {
    const localUris: string[] = [];
    let anyFailed = false;
    const cacheDir = context.cacheDir;
    for (let i = 0; i < uris.length; i++) {
      const uri = uris[i];
      const providerMime = mimeTypes[i];
      if (!ShareMediaMimeUtils.isAllowedMediaUri(uri, providerMime)) {
        continue;
      }
      try {
        const local = await ShareIntentMediaImporter.copyToCache(cacheDir, uri);
        if (local === undefined) {
          anyFailed = true;
          continue;
        }
        localUris.push(ShareIntentMediaImporter.withFileExtension(local, providerMime));
      } catch (_e) {
        anyFailed = true;
      }
    }
    const result: ShareImportResult = { localUris, anyFailed };
    return result;
  }

  private static async copyToCache(cacheDir: string, uri: string): Promise<string | undefined> {
    const baseName = `share_${Date.now()}_${Math.floor(Math.random() * 10000)}`;
    const targetPath = `${cacheDir}/${baseName}`;
    const src = fs.openSync(uri, fs.OpenMode.READ_ONLY);
    const dest = fs.openSync(targetPath, fs.OpenMode.READ_WRITE | fs.OpenMode.CREATE);
    try {
      fs.copyFileSync(src.fd, dest.fd);
    } finally {
      fs.closeSync(src);
      fs.closeSync(dest);
    }
    return targetPath;
  }

  /** ShareIntentReceiverActivity.withFileExtension */
  static withFileExtension(localPath: string, mimeType: string | undefined): string {
    if (mimeType === undefined || mimeType.length === 0) {
      return localPath;
    }
    if (ShareMediaMimeUtils.getExtension(localPath) !== undefined) {
      return localPath;
    }
    const extension = ShareMediaMimeUtils.getExtensionForMimeType(mimeType);
    if (extension === undefined) {
      return localPath;
    }
    if (ShareMediaMimeUtils.getMimeTypeForExtension(extension) === undefined) {
      return localPath;
    }
    const renamed = localPath.endsWith('.') ? `${localPath.substring(0, localPath.length - 1)}.${extension}` :
      `${localPath}.${extension}`;
    try {
      if (fs.accessSync(renamed)) {
        return localPath;
      }
      fs.renameSync(localPath, renamed);
      return renamed;
    } catch (_e) {
      return localPath;
    }
  }
}