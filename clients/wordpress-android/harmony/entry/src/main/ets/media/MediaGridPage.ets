import { MediaGridItem, MediaGridPageViewModel } from './viewmodel/MediaGridPageViewModel';

@Builder
export function MediaGridPageBuilder() {
  MediaGridPage()
}

// Embedded by MediaBrowserPage; callbacks mirror MediaGridListener and the empty view action.
@ComponentV2
export struct MediaGridContent {
  @Param items: MediaGridItem[] = [];
  @Param filter: number = 0;
  @Param query: string = '';
  @Param emptyState: string = 'empty';
  @Param canUpload: boolean = false;
  @Param canMultiselect: boolean = false;
  @Param picker: boolean = false;
  @Param landscape: boolean = false;
  @Event onAdd: () => void = () => {};
  @Event onRefresh: () => void = () => {};
  @Event onItem: (id: number, longPress: boolean) => void = () => {};
  @Event onSelection: (ids: number[]) => void = () => {};
  @Event onRetry: (id: number) => void = () => {};
  @Event onDelete: (id: number) => void = () => {};
  @Event onLoadMore: () => void = () => {};
  @Local private model: MediaGridPageViewModel = new MediaGridPageViewModel();

  private emptyTitle(): Resource {
    if (this.emptyState === 'loading') { return $r('app.string.media_fetching'); }
    if (this.emptyState === 'network') { return $r('app.string.no_network_message'); }
    if (this.emptyState === 'permission') { return $r('app.string.media_error_no_permission'); }
    if (this.emptyState === 'error') { return $r('app.string.error_refresh_media'); }
    if (this.query.length > 0) { return $r('app.string.media_empty_search_list'); }
    if (this.filter === 1) { return $r('app.string.media_empty_image_list'); }
    if (this.filter === 2) { return $r('app.string.media_empty_documents_list'); }
    if (this.filter === 3) { return $r('app.string.media_empty_videos_list'); }
    if (this.filter === 4) { return $r('app.string.media_empty_audio_list'); }
    return $r('app.string.media_empty_list');
  }

  private select(item: MediaGridItem, longPress: boolean): void {
    if (this.picker && (item.local || item.uploadState === 'deleting' || item.uploadState === 'deleted')) { return; }
    if (this.canMultiselect && !longPress) {
      this.model.toggle(item.id);
      this.onSelection(this.model.selectedIds);
    } else {
      this.onItem(item.id, longPress);
    }
  }

  @Builder
  private tile(item: MediaGridItem) {
    Stack({ alignContent: Alignment.Center }) {
      if ((item.mime.startsWith('image/') || item.mime.startsWith('video/')) && item.thumbnail.length > 0) {
        Image(item.thumbnail).width('100%').height('100%').objectFit(ImageFit.Cover)
      } else {
        Column() {
          Text(item.mime.split('/')[1] || '').fontWeight(FontWeight.Bold).maxLines(1)
          Text(item.name).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        }.width('100%').height('100%').justifyContent(FlexAlign.Center).padding(16)
      }
      if (item.mime.startsWith('video/')) {
        Image($r('app.media.ic_play_white_black_24dp')).width(24).height(24).hitTestBehavior(HitTestMode.None)
      }
      if (item.uploadState === 'failed') {
        Row() {
          Button($r('app.string.media_grid_item_retry_desc')).onClick(() => this.onRetry(item.id))
          Button($r('app.string.media_grid_item_trash_desc')).onClick(() => this.onDelete(item.id))
        }
      } else if (item.uploadState === 'uploading' || item.uploadState === 'queued' || item.uploadState === 'deleting') {
        LoadingProgress().width(24).height(24)
      }
      if (this.model.selectedPosition(item.id) >= 0) {
        Text((this.model.selectedPosition(item.id) + 1).toString()).align(Alignment.Bottom)
      }
    }
    .width('100%').aspectRatio(4 / 3).padding(2)
    .onClick(() => this.select(item, false))
    .gesture(LongPressGesture().onAction(() => this.select(item, true)))
  }

  build() {
    Column() {
      if (this.model.visible(this.items, this.filter, this.query).length === 0) {
        Column() {
          if (this.emptyState === 'loading') { LoadingProgress().width(32).height(32) }
          Text(this.emptyTitle()).textAlign(TextAlign.Center)
          if (this.emptyState === 'empty' && this.query.length === 0) {
            Text($r('app.string.media_empty_list_subtitle')).textAlign(TextAlign.Center)
            if (this.canUpload) {
              Button($r('app.string.media_empty_upload_media')).onClick(() => this.onAdd())
            }
          }
        }.width('100%').height('100%').justifyContent(FlexAlign.Center).padding(16)
      } else {
        Grid() {
          ForEach(this.model.visible(this.items, this.filter, this.query), (item: MediaGridItem) => {
            GridItem() { this.tile(item) }
          }, (item: MediaGridItem) => `${item.id}:${item.name}:${item.mime}:${item.thumbnail}:${item.uploadState}:${this.model.selectedPosition(item.id)}`)
        }.columnsTemplate(this.landscape ? '1fr 1fr 1fr 1fr' : '1fr 1fr 1fr')
          .width('100%').height('100%').onReachEnd(() => this.onLoadMore())
      }
    }.width('100%').height('100%')
  }
}

@ComponentV2
export struct MediaGridPage {
  build() {
    NavDestination() {
      // TODO(data-layer): standalone grid is empty until a media repository is provided.
      MediaGridContent()
    }.hideTitleBar(true)
  }
}
