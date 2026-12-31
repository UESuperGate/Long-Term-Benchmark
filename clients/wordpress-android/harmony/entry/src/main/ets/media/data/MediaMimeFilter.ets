/** Grid filter index to mime prefix / API token. MediaGridFragment.java + MimeType.kt */
export function gridFilterToMimePrefix(filter: number): string | undefined {
  switch (filter) {
    case 1:
      return 'image/';
    case 2:
      return 'application/';
    case 3:
      return 'video/';
    case 4:
      return 'audio/';
    default:
      return undefined;
  }
}

export function gridFilterToWpComMime(filter: number): string | undefined {
  switch (filter) {
    case 1:
      return 'image';
    case 2:
      return 'application';
    case 3:
      return 'video';
    case 4:
      return 'audio';
    default:
      return undefined;
  }
}

export function gridFilterToRsMime(filter: number): string | undefined {
  switch (filter) {
    case 1:
      return 'IMAGE';
    case 2:
      return 'APPLICATION';
    case 3:
      return 'VIDEO';
    case 4:
      return 'AUDIO';
    default:
      return undefined;
  }
}

export function pickerTypeToWpComMime(type: string): string {
  switch (type.toUpperCase()) {
    case 'VIDEO':
      return 'video';
    case 'AUDIO':
      return 'audio';
    case 'DOCUMENT':
    case 'APPLICATION':
      return 'application';
    default:
      return 'image';
  }
}