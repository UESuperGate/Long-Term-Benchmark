/* Port of StickerRecord, StickerPackRecord, StickerLocator, DatabaseAttachment (v8.33.2). */

export class StickerRecord {
  rowId: number;
  packId: string;
  packKey: string;
  stickerId: number;
  emoji: string;
  contentType: string;
  isCover: boolean;
  favoritedAt: number;
  uri: string;
  isFavorite: boolean;

  constructor(
    rowId: number,
    packId: string,
    packKey: string,
    stickerId: number,
    emoji: string,
    contentType: string,
    isCover: boolean,
    favoritedAt: number = 0
  ) {
    this.rowId = rowId;
    this.packId = packId;
    this.packKey = packKey;
    this.stickerId = stickerId;
    this.emoji = emoji;
    this.contentType = contentType;
    this.isCover = isCover;
    this.favoritedAt = favoritedAt;
    this.uri = `content://org.thoughtcrime.securesms/sticker/${rowId}`;
    this.isFavorite = favoritedAt > 0;
  }
}

export class StickerPackRecord {
  packId: string;
  packKey: string;
  title: string;
  author: string;
  cover: StickerRecord;
  isInstalled: boolean;
  isHidden: boolean;

  constructor(
    packId: string,
    packKey: string,
    title: string,
    author: string,
    cover: StickerRecord,
    isInstalled: boolean,
    isHidden: boolean = false
  ) {
    this.packId = packId;
    this.packKey = packKey;
    this.title = title;
    this.author = author;
    this.cover = cover;
    this.isInstalled = isInstalled;
    this.isHidden = isHidden;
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
