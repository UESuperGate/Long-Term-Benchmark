/* Port of StickerRecord, StickerPackRecord, StickerLocator, DatabaseAttachment (v8.30.3). */

export class StickerRecord {
  rowId: number;
  packId: string;
  packKey: string;
  stickerId: number;
  emoji: string;
  contentType: string;
  isCover: boolean;
  uri: string;

  constructor(
    rowId: number,
    packId: string,
    packKey: string,
    stickerId: number,
    emoji: string,
    contentType: string,
    isCover: boolean
  ) {
    this.rowId = rowId;
    this.packId = packId;
    this.packKey = packKey;
    this.stickerId = stickerId;
    this.emoji = emoji;
    this.contentType = contentType;
    this.isCover = isCover;
    this.uri = `content://org.thoughtcrime.securesms/sticker/${rowId}`;
  }
}

export class StickerPackRecord {
  packId: string;
  packKey: string;
  title: string;
  author: string;
  cover: StickerRecord;
  isInstalled: boolean;

  constructor(
    packId: string,
    packKey: string,
    title: string,
    author: string,
    cover: StickerRecord,
    isInstalled: boolean
  ) {
    this.packId = packId;
    this.packKey = packKey;
    this.title = title;
    this.author = author;
    this.cover = cover;
    this.isInstalled = isInstalled;
  }
}

export class InstalledStickerPackSyncRecord {
  packId: string;
  packKey: string;
  position: number;
  installed: boolean;
  deletedTimestampMs: number;
  storageServiceId: string | null;

  constructor(
    packId: string,
    packKey: string,
    position: number,
    installed: boolean,
    deletedTimestampMs: number,
    storageServiceId: string | null
  ) {
    this.packId = packId;
    this.packKey = packKey;
    this.position = position;
    this.installed = installed;
    this.deletedTimestampMs = deletedTimestampMs;
    this.storageServiceId = storageServiceId;
  }
}

export class StickerLocator {
  packId: string;
  packKey: string;
  stickerId: number;
  emoji: string;

  constructor(packId: string, packKey: string, stickerId: number, emoji: string) {
    this.packId = packId;
    this.packKey = packKey;
    this.stickerId = stickerId;
    this.emoji = emoji;
  }
}

export class DatabaseAttachment {
  attachmentId: number;
  contentType: string | null;
  dataFile: string;
  stickerLocator: StickerLocator | null;

  constructor(
    attachmentId: number,
    contentType: string | null,
    dataFile: string,
    stickerLocator: StickerLocator | null
  ) {
    this.attachmentId = attachmentId;
    this.contentType = contentType;
    this.dataFile = dataFile;
    this.stickerLocator = stickerLocator;
  }
}
