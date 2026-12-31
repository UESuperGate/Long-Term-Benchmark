import { mediaStoreService } from '../service/MediaStoreService';

export interface MediaPreviewArguments {
  content_uri?: string;
  media_id?: number;
  id_list?: string[];
  preview_type?: string;
  title?: string;
  video_thumb?: string;
  local_media_id?: number;
}

@ObservedV2
export class MediaPreviewPageViewModel {
  @Trace contentUri: string = '';
  @Trace items: string[] = [];
  @Trace index: number = 0;
  @Trace multiIds: boolean = false;
  @Trace toolbarVisible: boolean = true;
  @Trace missing: boolean = false;
  @Trace title: string = '';
  @Trace videoThumbnail: string = '';
  @Trace initialIndex: number = 0;

  async initialize(args: MediaPreviewArguments): Promise<void> {
    let uri = args.content_uri ?? '';
    if (args.local_media_id !== undefined && args.local_media_id > 0) {
      const media = await mediaStoreService.getMediaByLocalId(args.local_media_id);
      if (media !== undefined) {
        uri = mediaStoreService.previewUriForMedia(media);
        this.title = media.title;
        this.videoThumbnail = media.thumbnailUrl;
      }
    } else if (args.media_id !== undefined && args.media_id > 0 && uri.length === 0) {
      const localId = await mediaStoreService.getMediaLocalIdByRemote(args.media_id);
      if (localId > 0) {
        const media = await mediaStoreService.getMediaByLocalId(localId);
        if (media !== undefined) {
          uri = mediaStoreService.previewUriForMedia(media);
          this.title = media.title;
          this.videoThumbnail = media.thumbnailUrl;
        }
      }
    }
    this.contentUri = uri;
    this.missing = this.contentUri.length === 0;
    this.multiIds = args.preview_type === 'MULTI_MEDIA_IDS';
    const isMulti = this.multiIds || args.preview_type === 'MULTI_IMAGE_URLS';
    if (isMulti && args.id_list && args.id_list.length > 1) {
      const resolved: string[] = [];
      for (let i = 0; i < args.id_list.length; i++) {
        const id = Number(args.id_list[i]);
        const localId = id > 0 ? await mediaStoreService.getMediaLocalIdByRemote(id) : 0;
        if (localId > 0) {
          const media = await mediaStoreService.getMediaByLocalId(localId);
          if (media !== undefined) {
            resolved.push(mediaStoreService.previewUriForMedia(media));
            continue;
          }
        }
        resolved.push(args.id_list[i]);
      }
      this.items = resolved;
    } else {
      this.items = [this.contentUri];
    }
    const selected = this.multiIds ? String(args.media_id ?? 0) : this.contentUri;
    const initial = this.items.indexOf(selected);
    this.index = initial < 0 ? 0 : initial;
    this.initialIndex = this.index;
    if (this.title.length === 0) {
      this.title = args.title ?? '';
    }
    if (this.videoThumbnail.length === 0) {
      this.videoThumbnail = args.video_thumb ?? '';
    }
  }
}