/** Mirrors fluxc MediaUtils / MimeTypes supported image & video types for share intake. */
const SUPPORTED_IMAGE: string[] = [
  'image/jpeg', 'image/jpg', 'image/png', 'image/gif', 'image/webp', 'image/bmp', 'image/heic', 'image/heif'
];
const SUPPORTED_VIDEO: string[] = [
  'video/mp4', 'video/quicktime', 'video/3gpp', 'video/3gpp2', 'video/webm', 'video/ogg', 'video/x-msvideo'
];

const EXT_TO_MIME: Map<string, string> = new Map([
  ['jpg', 'image/jpeg'], ['jpeg', 'image/jpeg'], ['png', 'image/png'], ['gif', 'image/gif'],
  ['webp', 'image/webp'], ['bmp', 'image/bmp'], ['heic', 'image/heic'], ['heif', 'image/heif'],
  ['mp4', 'video/mp4'], ['mov', 'video/quicktime'], ['3gp', 'video/3gpp'], ['3g2', 'video/3gpp2'],
  ['webm', 'video/webm'], ['ogv', 'video/ogg'], ['avi', 'video/x-msvideo']
]);

export class ShareMediaMimeUtils {
  static isSupportedImageMimeType(mime: string | undefined): boolean {
    if (mime === undefined || mime.length === 0) {
      return false;
    }
    return SUPPORTED_IMAGE.includes(mime.toLowerCase());
  }

  static isSupportedVideoMimeType(mime: string | undefined): boolean {
    if (mime === undefined || mime.length === 0) {
      return false;
    }
    return SUPPORTED_VIDEO.includes(mime.toLowerCase());
  }

  static getExtension(pathOrName: string): string | undefined {
    const idx = pathOrName.lastIndexOf('.');
    if (idx < 0 || idx + 1 >= pathOrName.length) {
      return undefined;
    }
    return pathOrName.substring(idx + 1).toLowerCase();
  }

  static getMimeTypeForExtension(extension: string): string | undefined {
    return EXT_TO_MIME.get(extension.toLowerCase());
  }

  static getExtensionForMimeType(mimeType: string): string | undefined {
    for (const entry of EXT_TO_MIME.entries()) {
      if (entry[1] === mimeType.toLowerCase()) {
        return entry[0];
      }
    }
    const slash = mimeType.indexOf('/');
    if (slash >= 0 && slash + 1 < mimeType.length) {
      return mimeType.substring(slash + 1);
    }
    return undefined;
  }

  static pathLooksLikeImage(path: string): boolean {
    const ext = ShareMediaMimeUtils.getExtension(path);
    if (ext === undefined) {
      return false;
    }
    const mime = ShareMediaMimeUtils.getMimeTypeForExtension(ext);
    return mime !== undefined && ShareMediaMimeUtils.isSupportedImageMimeType(mime);
  }

  static pathLooksLikeVideo(path: string): boolean {
    const ext = ShareMediaMimeUtils.getExtension(path);
    if (ext === undefined) {
      return false;
    }
    const mime = ShareMediaMimeUtils.getMimeTypeForExtension(ext);
    return mime !== undefined && ShareMediaMimeUtils.isSupportedVideoMimeType(mime);
  }

  static isAllowedMediaUri(uri: string, providerMime: string | undefined): boolean {
    if (ShareMediaMimeUtils.isSupportedImageMimeType(providerMime) ||
      ShareMediaMimeUtils.isSupportedVideoMimeType(providerMime)) {
      return true;
    }
  const path = uri;
    return ShareMediaMimeUtils.pathLooksLikeImage(path) || ShareMediaMimeUtils.pathLooksLikeVideo(path);
  }
}