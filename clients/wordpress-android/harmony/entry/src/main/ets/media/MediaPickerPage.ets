import { MediaPickerPageViewModel, MediaPickerPageArgs } from './viewmodel/MediaPickerPageViewModel';
import { MediaPickerContent } from './MediaPickerPage2';
import { PickerMediaItem } from './viewmodel/MediaPickerPage2ViewModel';
import { mediaStoreService } from './service/MediaStoreService';
import { stockMediaService } from './service/StockMediaService';
import { pickerTypeToWpComMime } from './data/MediaMimeFilter';
import { MediaRecord } from '../persistence/model/MediaRecord';
import { promptAction } from '@kit.ArkUI';
import { MediaPreviewRouteParams } from '../navigation/CommonRouteParams';

@Builder
export function MediaPickerPageBuilder() {
  MediaPickerPage()
}

@ComponentV2
export struct MediaPickerPage {
  @Local private model: MediaPickerPageViewModel = new MediaPickerPageViewModel();
  @Local private items: PickerMediaItem[] = [];
  @Local private state: string = 'loading';
  @Local private query: string = '';
  @Local private hasMore: boolean = false;
  @Local private loadingMore: boolean = false;
  @Local private progressVisible: boolean = false;
  private pathStack: NavPathStack = new NavPathStack();
  private searchTimer: number = -1;
  private insertTimer: number = -1;

  private libraryMimeTypes(): string[] {
    if (this.model.allowedTypes.length > 0) {
      return this.model.allowedTypes.map((t: string) => pickerTypeToWpComMime(t));
    }
    return ['image', 'video', 'audio', 'application'];
  }

  private mapRecords(records: MediaRecord[]): PickerMediaItem[] {
    const items: PickerMediaItem[] = [];
    for (let i = 0; i < records.length; i++) {
      const media = records[i];
      let kind: string = 'file';
      if (media.mimeType.startsWith('video/')) {
        kind = 'video';
      } else if (media.mimeType.startsWith('audio/')) {
        kind = 'audio';
      } else if (media.mimeType.startsWith('image/')) {
        kind = 'image';
      }
      const title = media.fileName.length > 0 ? media.fileName :
        (media.title.length > 0 ? media.title : 'unknown');
      const uri = media.thumbnailUrl.length > 0 ? media.thumbnailUrl : media.url;
      const item: PickerMediaItem = {
        id: String(media.localId),
        title,
        uri,
        kind
      };
      items.push(item);
    }
    return items;
  }

  aboutToDisappear(): void {
    clearTimeout(this.searchTimer);
    clearTimeout(this.insertTimer);
  }

  private async loadLibrary(loadMore: boolean): Promise<void> {
    if (this.model.source === 'stock') {
      const result = loadMore ?
        await stockMediaService.fetchNextPage(this.query) :
        await stockMediaService.fetchFirstPage(this.query);
      this.items = result.items;
      this.state = result.error !== undefined ? 'error' : (this.items.length === 0 ? 'empty' : 'ready');
      this.hasMore = result.canLoadMore;
      this.loadingMore = false;
      return;
    }
    const result = await mediaStoreService.fetchPickerLibrary(this.libraryMimeTypes(), loadMore, this.query);
    this.items = this.mapRecords(result.records);
    this.state = result.error !== undefined ? 'error' : (this.items.length === 0 ? 'empty' : 'ready');
    this.hasMore = result.canLoadMore;
    this.loadingMore = false;
  }

  private scheduleSearch(value: string): void {
    clearTimeout(this.searchTimer);
    this.searchTimer = setTimeout(() => {
      this.query = value;
      this.loadLibrary(false);
    }, 300);
  }

  private buildPickerResult(selectedIds: string[]): Record<string, Object> {
    const result: Record<string, Object> = {
      'result_ok': true,
      'source': this.model.source
    };
    const localIds: number[] = [];
    const remoteIds: number[] = [];
    for (let i = 0; i < selectedIds.length; i++) {
      const localId = Number(selectedIds[i]);
      if (localId > 0) {
        localIds.push(localId);
      }
    }
    if (localIds.length > 0) {
      result['result_local_ids'] = localIds;
    }
    return result;
  }

  private confirmSelection(selectedIds: string[]): void {
    this.progressVisible = true;
    clearTimeout(this.insertTimer);
    this.insertTimer = setTimeout(async () => {
      const remoteIds = await mediaStoreService.resolveRemoteIds(selectedIds.map((s: string) => Number(s)));
      const payload = this.buildPickerResult(selectedIds);
      if (remoteIds.length > 0) {
        payload['result_ids'] = remoteIds;
      }
      this.progressVisible = false;
      this.pathStack.pop(payload);
    }, 100);
  }

  @Builder
  private pickerTypeMenu() {
    Menu() {
      MenuItem({ content: $r('app.string.photo_picker_choose_photo_or_video') })
        .onClick(() => { this.model.systemPickerType = 'visual'; })
      MenuItem({ content: $r('app.string.photo_picker_choose_other_files') })
        .onClick(() => { this.model.systemPickerType = 'all'; })
    }
  }

  build() {
    NavDestination() {
      Column() {
        Row() {
          Button('×').onClick(() => { this.pathStack.pop({ 'result_ok': false }); })
          if (this.model.title.length > 0) {
            Text(this.model.title).layoutWeight(1)
          } else {
            Text($r('app.string.photo_picker_photo_or_video_title')).layoutWeight(1)
          }
          if (this.model.systemPickerEnabled) {
            Button($r('app.string.photo_picker_choose_file')).bindMenu(this.pickerTypeMenu)
          }
        }.width('100%')

        TextInput({ placeholder: $r('app.string.search'), text: this.query })
          .onChange((value: string) => { this.scheduleSearch(value); })
          .width('100%')

        MediaPickerContent({
          items: this.items,
          state: this.state,
          query: this.query,
          hasMore: this.hasMore,
          loadingMore: this.loadingMore,
          showSystemPicker: this.model.systemPickerEnabled,
          showSourceSwitch: this.model.source !== 'stock',
          showCamera: this.model.source === 'device',
          onDone: (ids: string[]) => { this.confirmSelection(ids); },
          onPreview: (item: PickerMediaItem) => {
            const preview: MediaPreviewRouteParams = { content_uri: item.uri, title: item.title };
            this.pathStack.pushPathByName('MediaPreviewPage', preview);
          },
          onSwitchSource: () => {
            this.model.source = this.model.source === 'wordpress' ? 'device' : 'wordpress';
            this.loadLibrary(false);
          },
          onCamera: () => {
            promptAction.showToast({ message: $r('app.string.error_media_sdcard_required') });
          },
          onSystemPicker: () => { this.model.systemPickerType = 'visual'; },
          onRetry: () => { this.state = 'loading'; this.loadLibrary(false); },
          onLoadMore: () => {
            if (this.hasMore && !this.loadingMore) {
              this.loadingMore = true;
              this.loadLibrary(true);
            }
          }
        }).layoutWeight(1)

        if (this.progressVisible) {
          Column() {
            LoadingProgress().width(32).height(32)
            Text($r('app.string.loading'))
            Button($r('app.string.cancel')).onClick(() => {
              clearTimeout(this.insertTimer);
              this.progressVisible = false;
            })
          }.width('100%').padding(16)
        }
      }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
    }
    .hideTitleBar(true)
    .onReady(async (ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
      const args = ctx.pathInfo.param as MediaPickerPageArgs;
      if (args) { this.model.configure(args); }
      await this.loadLibrary(false);
    })
  }
}