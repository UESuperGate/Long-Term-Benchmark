export class StickerUrl {
  static createShareLink(packId: string, packKey: string): string {
    return `https://signal.art/addstickers/#pack_id=${packId}&pack_key=${packKey}`;
  }
}