import { MediaBrowserArguments, MediaBrowserPageViewModel } from './viewmodel/MediaBrowserPageViewModel';
import { MediaGridContent } from './MediaGridPage';
import { MediaGridItem } from './viewmodel/MediaGridPageViewModel';
import { mediaStoreService } from './service/MediaStoreService';
import { promptAction } from '@kit.ArkUI';
import {
  MediaLocalIdRouteParams,
  MediaPickerPopResult,
  MediaPickerResultParams,
  MediaPickerSourceParams,
  MediaPreviewRouteParams
} from '../navigation/CommonRouteParams';

@Builder
export function MediaBrowserPageBuilder() {
  MediaBrowserPage()
}

@ComponentV2
export struct MediaBrowserPage {
  @Local private model: MediaBrowserPageViewModel = new MediaBrowserPageViewModel();
  @Local private items: MediaGridItem[] = [];
  @Local private emptyState: string = 'loading';
  @Local private refreshing: boolean = false;
  @Local private canLoadMore: boolean = false;
  @Local private landscape: boolean = false;
  private pathStack: NavPathStack = new NavPathStack();

  private async reload(loadMore: boolean = false): Promise<void> {
    const searching = this.model.query.trim().length > 0;
    const result = await mediaStoreService.fetchBrowserPage(this.model.filter, loadMore, searching);
    this.items = result.items;
    this.emptyState = result.emptyState;
    this.canLoadMore = result.canLoadMore;
    this.refreshing = false;
  }

  private async finishSelection(): Promise<void> {
    const remoteIds = await mediaStoreService.resolveRemoteIds(this.model.selectedIds);
    if (this.model.selectedIds.length > 0 && remoteIds.length === 0) {
      promptAction.showToast({ message: $r('app.string.media_file_not_found') });
      return;
    }
    const payload: MediaPickerPopResult = remoteIds.length > 0
      ? { result_ok: true, result_ids: remoteIds }
      : { result_ok: true };
    this.pathStack.pop(payload);
  }

  @Builder
  private filterTab(label: Resource, filter: number) {
    Text(label)
      .fontWeight(this.model.filter === filter ? FontWeight.Medium : FontWeight.Regular)
      .padding({ left: 16, right: 16, top: 14, bottom: 14 })
      .onClick(() => {
        this.model.filter = filter;
        this.reload(false);
      })
  }

  @Builder
  private addMenu() {
    Menu() {
      MenuItem({ content: $r('app.string.photo_picker_capture_photo') }).onClick(() => {
        this.model.showCameraDialog = true;
      })
      if (!this.model.singleImage) {
        MenuItem({ content: $r('app.string.photo_picker_capture_video') }).onClick(() => {
          this.model.showCameraDialog = true;
        })
      }
      MenuItem({ content: $r('app.string.photo_picker_choose_file') }).onClick(() => {
        const deviceParams: MediaPickerSourceParams = { source: 'device' };
        this.pathStack.pushPathByName('MediaPickerPage', deviceParams);
      })
      if (this.model.stockMedia) {
        MenuItem({ content: $r('app.string.photo_picker_stock_media') }).onClick(() => {
          const stockParams: MediaPickerSourceParams = { source: 'stock' };
          this.pathStack.pushPathByName('MediaPickerPage', stockParams);
        })
      }
    }
  }

  build() {
    NavDestination() {
      Column() {
        Row() {
          Button('×').onClick(() => {
            if (this.model.searching) { this.model.closeSearch(); this.reload(false); } else { this.pathStack.pop(); }
          })
          if (this.model.searching) {
            TextInput({ placeholder: $r('app.string.search'), text: this.model.query })
              .layoutWeight(1)
              .onChange((value: string) => {
                this.model.query = value;
                this.reload(false);
              })
              .onSubmit(() => { this.model.searching = false; })
          } else {
            Text($r('app.string.wp_media_title')).layoutWeight(1)
            if (this.model.canMultiselect && this.model.selectedIds.length > 0) {
              Button($r('app.string.done')).onClick(() => { this.finishSelection(); })
            }
            Button($r('app.string.search')).onClick(() => { this.model.searching = true; })
            if (this.model.canUpload) {
              Button($r('app.string.new_media'))
                .bindMenu(this.addMenu)
            }
          }
        }.width('100%')

        if (this.model.canFilter && !this.model.searching) {
          Scroll() {
            Row() {
              this.filterTab($r('app.string.media_all'), 0)
              this.filterTab($r('app.string.media_images'), 1)
              this.filterTab($r('app.string.media_documents'), 2)
              this.filterTab($r('app.string.media_videos'), 3)
              if (this.model.showAudio) { this.filterTab($r('app.string.media_audio'), 4) }
            }
          }.scrollable(ScrollDirection.Horizontal).width('100%').align(Alignment.TopStart)
        }

        Refresh({ refreshing: $$this.refreshing }) {
          Column() {
            MediaGridContent({
              items: this.items,
              filter: this.model.filter,
              query: this.model.query,
              emptyState: this.emptyState,
              canUpload: this.model.canUpload && !this.model.canMultiselect,
              picker: this.model.picker,
              canMultiselect: this.model.canMultiselect,
              landscape: this.landscape,
              onAdd: () => { this.model.showCameraDialog = true; },
              onRefresh: () => { this.refreshing = true; this.reload(false); },
              onSelection: (ids: number[]) => { this.model.selectedIds = ids; },
              onLoadMore: () => {
                if (this.canLoadMore && this.model.query.trim().length === 0) {
                  this.reload(true);
                }
              },
              onRetry: async (id: number) => {
                await mediaStoreService.retryUpload(id);
                await this.reload(false);
              },
              onDelete: async (id: number) => {
                await mediaStoreService.deleteMediaLocalOrRemote(id);
                await this.reload(false);
              },
              onItem: async (id: number, longPress: boolean) => {
                const media = await mediaStoreService.getMediaByLocalId(id);
                if (media === undefined) {
                  promptAction.showToast({ message: $r('app.string.media_file_not_found') });
                  return;
                }
                if (media.uploadState === 'FAILED') {
                  return;
                }
                if (this.model.singlePicker && !longPress) {
                  const remoteId = media.mediaId;
                  if (remoteId <= 0) {
                    promptAction.showToast({ message: $r('app.string.media_file_not_found') });
                    return;
                  }
                  const pickResult: MediaPickerResultParams = { result_ok: true, result_ids: [remoteId] };
                  this.pathStack.pop(pickResult);
                } else if (this.model.picker && longPress) {
                  const settingsParams: MediaLocalIdRouteParams = { media_local_id: id };
                  this.pathStack.pushPathByName('MediaSettingsPage', settingsParams);
                } else if (!this.model.picker) {
                  const settingsParams: MediaLocalIdRouteParams = { media_local_id: id };
                  this.pathStack.pushPathByName('MediaSettingsPage', settingsParams);
                } else if (longPress) {
                  const settingsParams: MediaLocalIdRouteParams = { media_local_id: id };
                  this.pathStack.pushPathByName('MediaSettingsPage', settingsParams);
                } else {
                  const previewParams: MediaPreviewRouteParams = {
                    content_uri: mediaStoreService.previewUriForMedia(media),
                    media_id: media.mediaId,
                    local_media_id: id,
                    title: media.title
                  };
                  this.pathStack.pushPathByName('MediaPreviewPage', previewParams);
                }
              }
            })
          }.layoutWeight(1).width('100%')
        }.onRefreshing(() => {
          if (!this.model.canMultiselect) {
            this.refreshing = true;
            this.reload(false);
          }
        }).layoutWeight(1)

        if (this.model.showCameraDialog) {
          Button($r('app.string.cancel')).onClick(() => { this.model.showCameraDialog = false; })
        }

        if (this.model.canFilter && !this.model.searching && this.model.quotaText.length > 0) {
          Text(this.model.quotaText).width('100%').textAlign(TextAlign.Center).padding(8)
        }
      }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
    }
    .hideTitleBar(true)
    .onReady(async (context: NavDestinationContext) => {
      this.pathStack = context.pathStack;
      const args = context.pathInfo.param as MediaBrowserArguments;
      if (args) {
        this.model.configure(args);
        if (args.launch_photo_picker) {
          const deviceParams: MediaPickerSourceParams = { source: 'device' };
        this.pathStack.pushPathByName('MediaPickerPage', deviceParams);
        }
      }
      await this.reload(false);
    })
  }
}