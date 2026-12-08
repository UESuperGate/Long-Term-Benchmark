/* Port of AppDependencies, DatabaseObserver, AttachmentTable, StickerTables, StickerJobs, SignalStore, RemoteConfig, BlessedPacks (v8.33.2). */
import {
  AccountValues,
  BackgroundExecutor,
  BlobStore,
  DbRow,
  Job,
  JobManager,
  MainScheduler,
  MessageSender,
  PlatformUi,
  RemoteConfigValues,
  SqlDatabase,
  SqlTable,
  StorageService,
  WallClock
} from '../sdk/Sdk';
import {
  DatabaseAttachment,
  InstalledStickerPackSyncRecord,
  StickerLocator,
  StickerPackRecord,
  StickerRecord
} from '../core/SignalModels';

export interface DbObserverCallback {
  onChanged(): void;
}

export class DatabaseObserver {
  private executor: BackgroundExecutor;
  private stickerObservers: DbObserverCallback[] = [];
  private stickerPackObservers: DbObserverCallback[] = [];

  constructor(executor: BackgroundExecutor) {
    this.executor = executor;
  }

  registerStickerObserver(listener: DbObserverCallback): void {
    if (!this.stickerObservers.includes(listener)) {
      this.stickerObservers.push(listener);
    }
  }

  registerStickerPackObserver(listener: DbObserverCallback): void {
    if (!this.stickerPackObservers.includes(listener)) {
      this.stickerPackObservers.push(listener);
    }
  }

  unregisterObserver(listener: DbObserverCallback): void {
    this.stickerObservers = this.stickerObservers.filter((item: DbObserverCallback) => item !== listener);
    this.stickerPackObservers = this.stickerPackObservers.filter((item: DbObserverCallback) => item !== listener);
  }

  notifyStickerObservers(): void {
    const copy = this.stickerObservers.slice();
    for (const obs of copy) {
      this.executor.execute(() => obs.onChanged());
    }
  }

  notifyStickerPackObservers(): void {
    const copy = this.stickerPackObservers.slice();
    for (const obs of copy) {
      this.executor.execute(() => obs.onChanged());
    }
  }
}

export class AppDependencyProvider {
  mainScheduler: MainScheduler;
  backgroundExecutor: BackgroundExecutor;
  clock: WallClock;
  database: SqlDatabase;
  blobStore: BlobStore;
  remoteConfig: RemoteConfigValues;
  accountValues: AccountValues;
  jobManager: JobManager;
  storageService: StorageService;
  messageSender: MessageSender;
  platformUi: PlatformUi;

  constructor(
    mainScheduler: MainScheduler,
    backgroundExecutor: BackgroundExecutor,
    clock: WallClock,
    database: SqlDatabase,
    blobStore: BlobStore,
    remoteConfig: RemoteConfigValues,
    accountValues: AccountValues,
    jobManager: JobManager,
    storageService: StorageService,
    messageSender: MessageSender,
    platformUi: PlatformUi
  ) {
    this.mainScheduler = mainScheduler;
    this.backgroundExecutor = backgroundExecutor;
    this.clock = clock;
    this.database = database;
    this.blobStore = blobStore;
    this.remoteConfig = remoteConfig;
    this.accountValues = accountValues;
    this.jobManager = jobManager;
    this.storageService = storageService;
    this.messageSender = messageSender;
    this.platformUi = platformUi;
  }
}

export class AppDependencies {
  private static provider: AppDependencyProvider | null = null;
  static databaseObserver: DatabaseObserver;

  static init(provider: AppDependencyProvider): void {
    AppDependencies.provider = provider;
    AppDependencies.databaseObserver = new DatabaseObserver(provider.backgroundExecutor);
  }

  private static req(): AppDependencyProvider {
    if (AppDependencies.provider === null) {
      throw new Error('AppDependencies not initialized');
    }
    return AppDependencies.provider;
  }

  static get mainScheduler(): MainScheduler { return AppDependencies.req().mainScheduler; }
  static get backgroundExecutor(): BackgroundExecutor { return AppDependencies.req().backgroundExecutor; }
  static get clock(): WallClock { return AppDependencies.req().clock; }
  static get database(): SqlDatabase { return AppDependencies.req().database; }
  static get blobStore(): BlobStore { return AppDependencies.req().blobStore; }
  static get remoteConfig(): RemoteConfigValues { return AppDependencies.req().remoteConfig; }
  static get accountValues(): AccountValues { return AppDependencies.req().accountValues; }
  static get jobManager(): JobManager { return AppDependencies.req().jobManager; }
  static get storageService(): StorageService { return AppDependencies.req().storageService; }
  static get messageSender(): MessageSender { return AppDependencies.req().messageSender; }
  static get platformUi(): PlatformUi { return AppDependencies.req().platformUi; }
}

export class SignalDispatchers {
  static io<T>(work: () => T, onMain: (value: T) => void): void {
    AppDependencies.backgroundExecutor.execute(() => {
      const result = work();
      AppDependencies.mainScheduler.post(() => onMain(result));
    });
  }

  static main(block: () => void): void {
    AppDependencies.mainScheduler.post(block);
  }

  static executeIo(block: () => void): void {
    AppDependencies.backgroundExecutor.execute(block);
  }
}

export class RemoteConfig {
  static get internalUser(): boolean {
    return AppDependencies.remoteConfig.internalUser;
  }
}

export class SignalStore {
  static get isMultiDevice(): boolean {
    return AppDependencies.accountValues.isMultiDevice;
  }
}

export class StorageSyncHelper {
  private static keys: number = 0;

  static generateKey(): string {
    StorageSyncHelper.keys += 1;
    return `storage-key-${StorageSyncHelper.keys}`;
  }

  static scheduleSyncForDataChange(): void {
    AppDependencies.storageService.scheduleSyncForDataChange();
  }
}

export class BlessedPacks {
  private static ALL_IDS: string[] = [
    'fb535407d2f6497ec074df8b9c51dd1d',
    '9acc9e8aba563d26a4994e69263e3b25',
    'e61fa0867031597467ccc036cc65d403',
    'cca32f5b905208b7d0f1e17f23fdc185',
    'cfc50156556893ef9838069d3890fe49'
  ];

  static contains(packId: string): boolean {
    return BlessedPacks.ALL_IDS.includes(packId);
  }
}

export class StickerPackDownloadJob implements Job {
  static readonly KEY: string = 'StickerPackDownloadJob';
  factoryKey: string = StickerPackDownloadJob.KEY;
  private packId: string;
  private packKey: string;
  private isReferencePack: boolean;
  private notify: boolean;

  private constructor(packId: string, packKey: string, isReferencePack: boolean, notify: boolean) {
    this.packId = packId;
    this.packKey = packKey;
    this.isReferencePack = isReferencePack;
    this.notify = notify;
  }

  static forInstall(packId: string, packKey: string, notify: boolean): StickerPackDownloadJob {
    return new StickerPackDownloadJob(packId, packKey, false, notify);
  }

  static forReference(packId: string, packKey: string): StickerPackDownloadJob {
    return new StickerPackDownloadJob(packId, packKey, true, false);
  }

  serialize(): Record<string, Object | null> {
    const out: Record<string, Object | null> = {};
    out['pack_id'] = this.packId;
    out['pack_key'] = this.packKey;
    out['reference_pack'] = this.isReferencePack;
    out['notify'] = this.notify;
    return out;
  }
}

export class StickerDownloadJob implements Job {
  static readonly KEY: string = 'StickerDownloadJob';
  factoryKey: string = StickerDownloadJob.KEY;
  private packId: string;
  private packKey: string;
  private stickerId: number;
  private emoji: string;
  private contentType: string | null;
  private notify: boolean;
  private isFavorite: boolean;

  private constructor(
    packId: string,
    packKey: string,
    stickerId: number,
    emoji: string,
    contentType: string | null,
    notify: boolean,
    isFavorite: boolean
  ) {
    this.packId = packId;
    this.packKey = packKey;
    this.stickerId = stickerId;
    this.emoji = emoji;
    this.contentType = contentType;
    this.notify = notify;
    this.isFavorite = isFavorite;
  }

  static forFavorite(
    packId: string,
    packKey: string,
    stickerId: number,
    emoji: string,
    contentType: string | null
  ): StickerDownloadJob {
    return new StickerDownloadJob(packId, packKey, stickerId, emoji, contentType, false, true);
  }

  serialize(): Record<string, Object | null> {
    const out: Record<string, Object | null> = {};
    out['pack_id'] = this.packId;
    out['pack_key'] = this.packKey;
    out['sticker_id'] = this.stickerId;
    out['emoji'] = this.emoji;
    out['content_type'] = this.contentType;
    out['notify'] = this.notify;
    out['favorite'] = this.isFavorite;
    return out;
  }
}

export class MultiDeviceStickerPackOperationJob implements Job {
  static readonly KEY: string = 'MultiDeviceStickerPackOperationJob';
  factoryKey: string = MultiDeviceStickerPackOperationJob.KEY;
  private packId: string;
  private packKey: string;
  private opType: string;

  constructor(packId: string, packKey: string, opType: string) {
    this.packId = packId;
    this.packKey = packKey;
    this.opType = opType;
  }

  serialize(): Record<string, Object | null> {
    const out: Record<string, Object | null> = {};
    out['pack_id'] = this.packId;
    out['pack_key'] = this.packKey;
    out['type'] = this.opType;
    return out;
  }
}

function rowNum(row: DbRow, col: string): number {
  const val = row[col];
  return typeof val === 'number' ? val : 0;
}

function rowStr(row: DbRow, col: string): string | null {
  const val = row[col];
  return typeof val === 'string' ? val : null;
}

export class PackPair {
  packId: string;
  packKey: string;

  constructor(packId: string, packKey: string) {
    this.packId = packId;
    this.packKey = packKey;
  }
}

export class AttachmentTable {
  static readonly TABLE_NAME: string = 'attachment';
  private database: SqlDatabase;

  constructor(database: SqlDatabase) {
    this.database = database;
  }

  getDownloadedStickerAttachment(stickerPackId: string, stickerId: number): DatabaseAttachment | null {
    const rows = this.database.table(AttachmentTable.TABLE_NAME).rows;
    let best: DbRow | null = null;
    let bestId = -1;
    for (const row of rows) {
      if (
        row['sticker_pack_id'] === stickerPackId &&
        rowNum(row, 'sticker_id') === stickerId &&
        rowNum(row, 'quote') === 0 &&
        row['data_file'] !== null &&
        row['data_file'] !== undefined &&
        rowNum(row, 'transfer_state') === 0
      ) {
        const id = rowNum(row, '_id');
        if (best === null || id > bestId) {
          best = row;
          bestId = id;
        }
      }
    }
    if (best === null) {
      return null;
    }
    const dataFile = rowStr(best, 'data_file') ?? '';
    const packKey = rowStr(best, 'sticker_pack_key') ?? '';
    const emoji = rowStr(best, 'sticker_emoji') ?? '';
    return new DatabaseAttachment(
      bestId,
      rowStr(best, 'content_type'),
      dataFile,
      new StickerLocator(stickerPackId, packKey, stickerId, emoji)
    );
  }

  getUnavailableStickerPacks(): PackPair[] {
    const stickerPackIds = new Set<string>();
    for (const r of this.database.table('sticker').rows) {
      const pid = rowStr(r, 'pack_id');
      if (pid !== null) {
        stickerPackIds.add(pid);
      }
    }
    const seen = new Set<string>();
    const result: PackPair[] = [];
    for (const r of this.database.table(AttachmentTable.TABLE_NAME).rows) {
      const pid = rowStr(r, 'sticker_pack_id');
      const pkey = rowStr(r, 'sticker_pack_key');
      if (pid !== null && pkey !== null && !stickerPackIds.has(pid)) {
        const composite = `${pid}:${pkey}`;
        if (!seen.has(composite)) {
          seen.add(composite);
          result.push(new PackPair(pid, pkey));
        }
      }
    }
    return result;
  }

  getStickerPackIds(): Set<string> {
    const ids = new Set<string>();
    for (const r of this.database.table(AttachmentTable.TABLE_NAME).rows) {
      const pid = rowStr(r, 'sticker_pack_id');
      if (pid !== null) {
        ids.add(pid);
      }
    }
    return ids;
  }

  getAttachmentStream(attachment: DatabaseAttachment): string {
    return AppDependencies.blobStore.read(attachment.dataFile);
  }
}

class CoverPackEntry {
  cover: DbRow;
  pack: DbRow;

  constructor(cover: DbRow, pack: DbRow) {
    this.cover = cover;
    this.pack = pack;
  }
}

export class StickerTables {
  static readonly MAX_FAVORITES: number = 500;
  private database: SqlDatabase;

  constructor(database: SqlDatabase) {
    this.database = database;
  }

  private get stickers(): SqlTable { return this.database.table('sticker'); }
  private get packs(): SqlTable { return this.database.table('sticker_pack'); }

  private packRow(packId: string): DbRow | undefined {
    return this.packs.rows.find((r: DbRow) => r['pack_id'] === packId);
  }

  private stickerRows(packId: string): DbRow[] {
    return this.stickers.rows.filter((r: DbRow) => r['pack_id'] === packId);
  }

  private stickerRow(packId: string, stickerId: number, cover: boolean): DbRow | undefined {
    const coverInt = cover ? 1 : 0;
    return this.stickers.rows.find(
      (r: DbRow) => r['pack_id'] === packId && rowNum(r, 'sticker_id') === stickerId && rowNum(r, 'cover') === coverInt
    );
  }

  private readStickerRecord(row: DbRow): StickerRecord {
    const pid = rowStr(row, 'pack_id') ?? '';
    const pack = this.packRow(pid);
    return new StickerRecord(
      rowNum(row, '_id'),
      pid,
      pack !== undefined ? (rowStr(pack, 'pack_key') ?? '') : '',
      rowNum(row, 'sticker_id'),
      rowStr(row, 'emoji') ?? '',
      rowStr(row, 'content_type') ?? '',
      rowNum(row, 'cover') === 1,
      rowNum(row, 'favorited_at')
    );
  }

  private readStickerPackRecord(cover: DbRow): StickerPackRecord {
    const pid = rowStr(cover, 'pack_id') ?? '';
    const pack = this.packRow(pid);
    if (pack === undefined) {
      throw new Error(`missing pack ${pid}`);
    }
    return new StickerPackRecord(
      pid,
      rowStr(pack, 'pack_key') ?? '',
      rowStr(pack, 'pack_title') ?? '',
      rowStr(pack, 'pack_author') ?? '',
      this.readStickerRecord(cover),
      rowNum(pack, 'installed') === 1,
      rowNum(pack, 'hidden') === 1
    );
  }

  private isInstalledOrFavorited(row: DbRow): boolean {
    const pid = rowStr(row, 'pack_id') ?? '';
    const pack = this.packRow(pid);
    return (pack !== undefined && rowNum(pack, 'installed') === 1) || rowNum(row, 'favorited_at') > 0;
  }

  private coverRows(onlyInstalled: boolean): StickerPackRecord[] {
    const pairs: CoverPackEntry[] = [];
    const seen = new Set<string>();
    for (const c of this.stickers.rows) {
      if (rowNum(c, 'cover') !== 1) {
        continue;
      }
      const pid = rowStr(c, 'pack_id');
      if (pid === null || seen.has(pid)) {
        continue;
      }
      const p = this.packRow(pid);
      if (p === undefined) {
        continue;
      }
      if (onlyInstalled && rowNum(p, 'installed') !== 1) {
        continue;
      }
      seen.add(pid);
      pairs.push(new CoverPackEntry(c, p));
    }
    pairs.sort((a: CoverPackEntry, b: CoverPackEntry) => {
      const posDiff = rowNum(a.pack, 'position') - rowNum(b.pack, 'position');
      if (posDiff !== 0) {
        return posDiff;
      }
      const idA = rowStr(a.pack, 'pack_id') ?? '';
      const idB = rowStr(b.pack, 'pack_id') ?? '';
      return idA < idB ? -1 : (idA > idB ? 1 : 0);
    });
    return pairs.map((entry: CoverPackEntry) => this.readStickerPackRecord(entry.cover));
  }

  getInstalledStickerPacks(): StickerPackRecord[] {
    return this.coverRows(true);
  }

  getAllStickerPacks(): StickerPackRecord[] {
    return this.coverRows(false);
  }

  getStickersForPack(packId: string): StickerRecord[] {
    const rows = this.stickerRows(packId).filter((r: DbRow) => rowNum(r, 'cover') === 0);
    rows.sort((a: DbRow, b: DbRow) => rowNum(a, 'sticker_id') - rowNum(b, 'sticker_id'));
    return rows.map((r: DbRow) => this.readStickerRecord(r));
  }

  getRecentlyUsedStickers(limit: number): StickerRecord[] {
    const rows = this.stickers.rows.filter(
      (r: DbRow) => rowNum(r, 'last_used') > 0 && rowNum(r, 'cover') === 0 && this.isInstalledOrFavorited(r)
    );
    rows.sort((a: DbRow, b: DbRow) => rowNum(b, 'last_used') - rowNum(a, 'last_used'));
    return rows.slice(0, limit).map((r: DbRow) => this.readStickerRecord(r));
  }

  getFavoriteStickers(): StickerRecord[] {
    const rows = this.stickers.rows.filter(
      (r: DbRow) => rowNum(r, 'favorited_at') > 0 && rowNum(r, 'cover') === 0 && (rowStr(r, 'file_path') ?? '') !== ''
    );
    rows.sort((a: DbRow, b: DbRow) => rowNum(b, 'favorited_at') - rowNum(a, 'favorited_at'));
    return rows.map((r: DbRow) => this.readStickerRecord(r));
  }

  getStickersByEmoji(emoji: string): StickerRecord[] {
    const rows = this.stickers.rows.filter(
      (r: DbRow) => rowNum(r, 'cover') === 0 && (rowStr(r, 'emoji') ?? '').includes(emoji) && this.isInstalledOrFavorited(r)
    );
    rows.sort((a: DbRow, b: DbRow) => {
      const pa = rowStr(a, 'pack_id') ?? '';
      const pb = rowStr(b, 'pack_id') ?? '';
      if (pa !== pb) {
        return pa < pb ? -1 : 1;
      }
      return rowNum(a, 'sticker_id') - rowNum(b, 'sticker_id');
    });
    return rows.map((r: DbRow) => this.readStickerRecord(r));
  }

  clearRecentlyUsedStickers(): void {
    for (const r of this.stickers.rows) {
      r['last_used'] = 0;
    }
    this.notifyStickerListeners();
  }

  isPackAvailableAsReference(packId: string): boolean {
    return this.stickerRows(packId).some((r: DbRow) => rowNum(r, 'cover') === 1);
  }

  updateStickerLastUsedTime(packId: string, stickerId: number, lastUsed: number): void {
    const row = this.stickerRow(packId, stickerId, false);
    if (row !== undefined) {
      row['last_used'] = lastUsed;
    }
    this.notifyStickerListeners();
    this.notifyStickerPackListeners();
  }

  getFavoriteCount(): number {
    return this.stickers.rows.filter((r: DbRow) => rowNum(r, 'favorited_at') > 0 && rowNum(r, 'cover') === 0).length;
  }

  isFavorite(packId: string, stickerId: number): boolean | null {
    const row = this.stickerRow(packId, stickerId, false);
    return row === undefined ? null : rowNum(row, 'favorited_at') > 0;
  }

  hasStickerFile(packId: string, stickerId: number): boolean {
    const row = this.stickerRow(packId, stickerId, false);
    return row !== undefined && (rowStr(row, 'file_path') ?? '') !== '';
  }

  setFavorite(packId: string, stickerId: number, isFavorite: boolean): void {
    const now = AppDependencies.clock.currentTimeMillis();
    const row = this.stickerRow(packId, stickerId, false);
    if (row !== undefined) {
      row['favorited_at'] = isFavorite ? now : 0;
      row['unfavorited_at'] = isFavorite ? 0 : now;
      row['storage_service_id'] = StorageSyncHelper.generateKey();
      StorageSyncHelper.scheduleSyncForDataChange();
    }
    this.notifyStickerListeners();
  }

  insertFavorite(
    packId: string,
    packKey: string,
    stickerId: number,
    emoji: string,
    contentType: string | null,
    data: string
  ): void {
    const filePath = AppDependencies.blobStore.write(data);
    const now = AppDependencies.clock.currentTimeMillis();

    if (this.packRow(packId) === undefined) {
      const stub: DbRow = {};
      stub['pack_id'] = packId;
      stub['pack_key'] = packKey;
      stub['pack_title'] = '';
      stub['pack_author'] = '';
      stub['installed'] = 0;
      this.packs.insert(stub);
    }
    const pRow = this.packRow(packId);
    if (pRow !== undefined && (rowStr(pRow, 'pack_key') ?? '') === '') {
      pRow['pack_key'] = packKey;
    }

    const existing = this.stickerRow(packId, stickerId, false);
    const existingFilePath = existing !== undefined ? rowStr(existing, 'file_path') : null;
    if (existing !== undefined) {
      existing['emoji'] = emoji;
      existing['content_type'] = contentType;
      existing['file_path'] = filePath;
      existing['favorited_at'] = now;
      existing['unfavorited_at'] = 0;
      existing['storage_service_id'] = StorageSyncHelper.generateKey();
    } else {
      const insertRow: DbRow = {};
      insertRow['pack_id'] = packId;
      insertRow['sticker_id'] = stickerId;
      insertRow['cover'] = 0;
      insertRow['emoji'] = emoji;
      insertRow['content_type'] = contentType;
      insertRow['file_path'] = filePath;
      insertRow['favorited_at'] = now;
      insertRow['unfavorited_at'] = 0;
      insertRow['storage_service_id'] = StorageSyncHelper.generateKey();
      this.stickers.insert(insertRow);
    }

    if (!this.isPackAvailableAsReference(packId)) {
      AppDependencies.jobManager.add(StickerPackDownloadJob.forReference(packId, packKey));
    }
    if (existingFilePath === null || existingFilePath === '') {
      AppDependencies.jobManager.add(StickerDownloadJob.forFavorite(packId, packKey, stickerId, emoji, contentType));
    } else {
      AppDependencies.blobStore.delete(existingFilePath);
    }
    StorageSyncHelper.scheduleSyncForDataChange();
    this.notifyStickerListeners();
  }

  hidePack(packId: string): boolean {
    const uninstalled = this.updatePackInstalled(packId, false);
    if (uninstalled) {
      this.deleteStickersInPackExceptCoverAndFavorites(packId);
    }
    const pack = this.packRow(packId);
    let hidden = false;
    if (pack !== undefined && rowNum(pack, 'hidden') === 0) {
      pack['hidden'] = 1;
      pack['unhidden_timestamp_ms'] = 0;
      pack['hidden_storage_service_id'] = StorageSyncHelper.generateKey();
      hidden = true;
    }
    if (uninstalled || hidden) {
      StorageSyncHelper.scheduleSyncForDataChange();
    }
    if (uninstalled) {
      this.notifyStickerListeners();
    }
    this.notifyStickerPackListeners();
    return uninstalled;
  }

  unhidePack(packId: string): void {
    if (this.markPackUnhidden(packId)) {
      StorageSyncHelper.scheduleSyncForDataChange();
      this.notifyStickerPackListeners();
    }
  }

  deleteOrphanedPacks(): void {
    const attachmentPackIds = SignalDatabase.attachments.getStickerPackIds();
    const syncedStickerPackIds = new Set<string>();
    for (const r of this.stickers.rows) {
      if (r['storage_service_id'] !== null && r['storage_service_id'] !== undefined) {
        const pid = rowStr(r, 'pack_id');
        if (pid !== null) {
          syncedStickerPackIds.add(pid);
        }
      }
    }
    const orphans: string[] = [];
    for (const p of this.packs.rows) {
      const pid = rowStr(p, 'pack_id');
      if (
        pid !== null &&
        rowNum(p, 'installed') === 0 &&
        (p['storage_service_id'] === null || p['storage_service_id'] === undefined) &&
        (p['hidden_storage_service_id'] === null || p['hidden_storage_service_id'] === undefined) &&
        !attachmentPackIds.has(pid) &&
        !syncedStickerPackIds.has(pid) &&
        !BlessedPacks.contains(pid)
      ) {
        orphans.push(pid);
      }
    }
    for (const pid of orphans) {
      this.deletePack(pid);
    }
    if (orphans.length > 0) {
      this.notifyStickerPackListeners();
      this.notifyStickerListeners();
    }
  }

  uninstallPacks(packIds: string[]): void {
    let transitioned = false;
    for (const pid of packIds) {
      transitioned = this.updatePackInstalled(pid, false) || transitioned;
      this.deleteStickersInPackExceptCoverAndFavorites(pid);
    }
    if (transitioned) {
      StorageSyncHelper.scheduleSyncForDataChange();
    }
    this.notifyStickerPackListeners();
    this.notifyStickerListeners();
  }

  getInstalledPackForStorageSync(packId: string): InstalledStickerPackSyncRecord | null {
    const pack = this.packRow(packId);
    if (pack === undefined) {
      return null;
    }
    return new InstalledStickerPackSyncRecord(
      packId,
      rowStr(pack, 'pack_key') ?? '',
      rowNum(pack, 'position'),
      rowNum(pack, 'installed') === 1,
      rowNum(pack, 'deleted_timestamp_ms'),
      rowStr(pack, 'storage_service_id')
    );
  }

  private getNextPosition(): number {
    let maxPos = -1;
    for (const p of this.packs.rows) {
      if (rowNum(p, 'installed') === 1) {
        const pos = rowNum(p, 'position');
        if (pos > maxPos) {
          maxPos = pos;
        }
      }
    }
    return maxPos + 1;
  }

  private updatePackInstalled(packId: string, installed: boolean): boolean {
    const existing = this.getInstalledPackForStorageSync(packId);
    if (existing !== null && existing.installed === installed) {
      return false;
    }
    const pack = this.packRow(packId);
    if (pack === undefined) {
      return false;
    }
    const now = AppDependencies.clock.currentTimeMillis();
    if (installed) {
      pack['position'] = this.getNextPosition();
      pack['installed'] = 1;
      pack['deleted_timestamp_ms'] = 0;
    } else {
      pack['installed'] = 0;
      pack['position'] = 0;
      pack['deleted_timestamp_ms'] = now;
    }
    pack['storage_service_id'] = StorageSyncHelper.generateKey();
    if (installed) {
      this.markPackUnhidden(packId);
    }
    return true;
  }

  private markPackUnhidden(packId: string): boolean {
    const pack = this.packRow(packId);
    if (pack === undefined || rowNum(pack, 'hidden') !== 1) {
      return false;
    }
    pack['hidden'] = 0;
    pack['unhidden_timestamp_ms'] = AppDependencies.clock.currentTimeMillis();
    pack['hidden_storage_service_id'] = StorageSyncHelper.generateKey();
    return true;
  }

  private deleteSticker(row: DbRow): void {
    this.stickers.delete(row);
    const fp = rowStr(row, 'file_path');
    if (fp !== null && fp.trim() !== '') {
      AppDependencies.blobStore.delete(fp);
    }
  }

  private deletePack(packId: string): void {
    for (const r of this.stickerRows(packId)) {
      if (rowNum(r, 'favorited_at') === 0 && (r['storage_service_id'] === null || r['storage_service_id'] === undefined)) {
        this.deleteSticker(r);
      }
    }
    const p = this.packRow(packId);
    if (p !== undefined) {
      this.packs.delete(p);
    }
  }

  private deleteStickersInPackExceptCoverAndFavorites(packId: string): void {
    for (const r of this.stickerRows(packId)) {
      if (
        rowNum(r, 'cover') === 0 &&
        rowNum(r, 'favorited_at') === 0 &&
        (r['storage_service_id'] === null || r['storage_service_id'] === undefined)
      ) {
        this.deleteSticker(r);
      }
    }
  }

  private notifyStickerListeners(): void {
    AppDependencies.databaseObserver.notifyStickerObservers();
  }

  private notifyStickerPackListeners(): void {
    AppDependencies.databaseObserver.notifyStickerPackObservers();
  }
}

export class SignalDatabase {
  static get stickers(): StickerTables {
    return new StickerTables(AppDependencies.database);
  }

  static get attachments(): AttachmentTable {
    return new AttachmentTable(AppDependencies.database);
  }
}
