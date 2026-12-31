import { mediaStoreService } from '../../media/service/MediaStoreService';
import { MediaRecord } from '../../persistence/model/MediaRecord';

export interface MediaSettingsArguments {
  media_local_id?: number; id_list?: string[]; url?: string; thumbnail?: string;
  title?: string; caption?: string; alt?: string; description?: string; filename?: string;
  filetype?: string; filesize?: string; dimensions?: string; duration?: string; uploadDate?: string;
  type?: string; editor?: boolean; sitePrivate?: boolean; link?: string; linkTargetBlank?: boolean;
}

@ObservedV2
export class MediaSettingsPageViewModel {
  @Trace title: string = ''; @Trace caption: string = ''; @Trace alt: string = '';
  @Trace description: string = ''; @Trace link: string = ''; @Trace linkTargetBlank: boolean = false;
  @Trace imageSize: number = 3; @Trace alignment: number = 0;
  @Trace editor: boolean = false; @Trace sitePrivate: boolean = false; @Trace type: string = 'image';
  @Trace url: string = ''; @Trace thumbnail: string = ''; @Trace filename: string = '';
  @Trace filetype: string = ''; @Trace filesize: string = ''; @Trace dimensions: string = '';
  @Trace duration: string = ''; @Trace uploadDate: string = '';
  @Trace deleteConfirm: boolean = false;
  @Trace operation: string = '';
  @Trace deleting: boolean = false;
  @Trace loadFailed: boolean = false;
  mediaId: number = 0;
  localMediaId: number = 0;
  ids: string[] = [];
  private original: MediaRecord | undefined;

  requestOperation(operation: string): void {
    this.operation = operation;
    if (operation === 'download') {
      this.startDownload();
      return;
    }
    if (operation === 'share') {
      this.operation = 'share';
      this.deleteConfirm = true;
      return;
    }
    if (operation === 'delete') {
      this.performDelete();
    }
  }

  private startDownload(): void {
    this.operation = 'download';
    this.deleteConfirm = true;
  }

  private async performDelete(): Promise<void> {
    this.deleting = true;
    const result = await mediaStoreService.deleteMediaLocalOrRemote(this.localMediaId);
    this.deleting = false;
    if (!result.ok) {
      this.operation = 'share';
      this.deleteConfirm = true;
    }
  }

  async initialize(args: MediaSettingsArguments): Promise<void> {
    this.localMediaId = args.media_local_id ?? 0;
    this.mediaId = args.media_local_id ?? 0;
    this.ids = args.id_list ?? [];
    if (this.localMediaId > 0) {
      const media = await mediaStoreService.getMediaByLocalId(this.localMediaId);
      if (media === undefined) {
        this.loadFailed = true;
        return;
      }
      this.original = media;
      this.applyMedia(media);
      return;
    }
    this.url = args.url ?? ''; this.thumbnail = args.thumbnail ?? ''; this.title = args.title ?? '';
    this.caption = args.caption ?? ''; this.alt = args.alt ?? ''; this.description = args.description ?? '';
    this.filename = args.filename ?? ''; this.filetype = args.filetype ?? ''; this.filesize = args.filesize ?? '';
    this.dimensions = args.dimensions ?? ''; this.duration = args.duration ?? ''; this.uploadDate = args.uploadDate ?? '';
    this.editor = args.editor ?? false; this.type = args.type ?? 'image'; this.sitePrivate = args.sitePrivate ?? false;
    this.link = args.link ?? ''; this.linkTargetBlank = args.linkTargetBlank ?? false;
  }

  private applyMedia(media: MediaRecord): void {
    this.localMediaId = media.localId;
    this.mediaId = media.mediaId;
    this.url = media.url;
    this.thumbnail = media.thumbnailUrl;
    this.title = media.title;
    this.caption = media.caption;
    this.alt = media.alt;
    this.description = media.description;
    this.filename = media.fileName;
    this.filetype = media.mimeType;
    this.uploadDate = media.uploadDate;
    this.dimensions = media.width > 0 ? `${media.width} x ${media.height}` : '';
    this.type = media.mimeType.startsWith('video/') ? 'video' :
      (media.mimeType.startsWith('audio/') ? 'audio' :
        (media.mimeType.startsWith('application/') ? 'document' : 'image'));
  }

  async saveIfChanged(): Promise<boolean> {
    if (this.editor || this.localMediaId <= 0) {
      return true;
    }
    const original = this.original;
    if (original === undefined) {
      return false;
    }
    if (original.title === this.title && original.caption === this.caption &&
      original.alt === this.alt && original.description === this.description) {
      return true;
    }
    const result = await mediaStoreService.updateMediaFields(this.localMediaId, {
      title: this.title,
      caption: this.caption,
      alt: this.alt,
      description: this.description
    });
    return result.ok;
  }
}