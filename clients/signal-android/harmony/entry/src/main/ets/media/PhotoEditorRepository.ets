let sourceUriCache: string = ''

export class PhotoEditorRepository {
  static setSourceUri(uri: string): void {
    sourceUriCache = uri
  }

  static getSourceUri(): string {
    return sourceUriCache
  }

  static async persistEditedBitmap(): Promise<string> {
    return sourceUriCache
  }
}