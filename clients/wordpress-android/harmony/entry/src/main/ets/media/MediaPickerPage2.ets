import { MediaPickerPage2ViewModel, PickerMediaItem } from './viewmodel/MediaPickerPage2ViewModel';
import { EmptyRouteParams, MediaPreviewRouteParams } from '../navigation/CommonRouteParams';

@Builder
export function MediaPickerPage2Builder() {
  MediaPickerPage2()
}

// MediaPickerFragment invokes its host listener for chosen items and icon actions.
@ComponentV2
export struct MediaPickerContent {
  @Param items: PickerMediaItem[] = [];
  @Param state: string = 'loading';
  @Param query: string = '';
  @Param allowMultiple: boolean = true;
  @Param showCamera: boolean = false;
  @Param showSystemPicker: boolean = false;
  @Param showSourceSwitch: boolean = false;
  @Param hasMore: boolean = false;
  @Param loadingMore: boolean = false;
  @Param showPartialAccess: boolean = false;
  @Param permissionDeniedPermanently: boolean = false;
  @Event onSelect: (ids: string[]) => void = () => {};
  @Event onDone: (ids: string[]) => void = () => {};
  @Event onPreview: (item: PickerMediaItem) => void = () => {};
  @Event onEdit: (ids: string[]) => void = () => {};
  @Event onCamera: () => void = () => {};
  @Event onSystemPicker: () => void = () => {};
  @Event onSwitchSource: () => void = () => {};
  @Event onPermission: (settings: boolean) => void = () => {};
  @Event onRetry: () => void = () => {};
  @Event onRefresh: () => void = () => {};
  @Event onLoadMore: () => void = () => {};
  @Local private model: MediaPickerPage2ViewModel = new MediaPickerPage2ViewModel();

  private toggle(item: PickerMediaItem): void {
    this.model.toggle(item.id, this.allowMultiple);
    this.onSelect(this.model.selectedIds);
  }

  private visibleItems(): PickerMediaItem[] {
    const search = this.query.trim().toLowerCase();
    return search.length === 0 ? this.items : this.items.filter((item: PickerMediaItem) =>
      item.title.toLowerCase().includes(search));
  }

  @Builder
  private mediaTile(item: PickerMediaItem) {
    Stack({ alignContent: Alignment.TopEnd }) {
      if (item.kind !== 'file' && item.uri.length > 0) {
        Image(item.uri).width('100%').height('100%').objectFit(ImageFit.Cover)
          .onClick(() => this.onPreview(item))
      } else {
        Column() {
          Text(item.title).maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
        }.width('100%').height('100%').justifyContent(FlexAlign.Center)
          .onClick(() => this.onPreview(item))
      }
      if (item.kind === 'video') {
        Image($r('app.media.ic_play_white_black_24dp')).width(24).height(24)
          .align(Alignment.Center).hitTestBehavior(HitTestMode.None)
      }
      Button(this.model.position(item.id) >= 0 ? (this.model.position(item.id) + 1).toString() : '○')
        .onClick(() => this.toggle(item))
    }.width('100%').aspectRatio(1).padding(1)
  }

  build() {
    Stack({ alignContent: Alignment.BottomEnd }) {
      Column() {
        if (this.showPartialAccess) {
          Row() {
            Button($r('app.string.photo_picker_soft_ask_allow')).onClick(() => this.onPermission(false))
            Button($r('app.string.settings')).onClick(() => this.onPermission(true))
          }.width('100%')
        }
        if (this.model.selectedIds.length > 0) {
          Row() {
            Text(this.model.selectedIds.length.toString()).layoutWeight(1)
            Button($r('app.string.edit')).onClick(() => this.onEdit(this.model.selectedIds))
            Button($r('app.string.done')).onClick(() => this.onDone(this.model.selectedIds))
          }.width('100%')
        }
        if (this.state === 'permission') {
          Column() {
            Text($r('app.string.photo_picker_soft_ask_photos_label', $r('app.string.app_name'))).textAlign(TextAlign.Center)
            Button($r('app.string.photo_picker_soft_ask_allow'))
              .onClick(() => this.onPermission(this.permissionDeniedPermanently))
          }.width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
        } else if (this.state === 'loading') {
          Column() {
            LoadingProgress().width(32).height(32)
            Text($r('app.string.loading'))
          }.width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
        } else if (this.state === 'error' || this.visibleItems().length === 0) {
          Column() {
            Text(this.query.length > 0 ? $r('app.string.media_empty_search_list') : $r('app.string.media_empty_list'))
              .textAlign(TextAlign.Center)
            if (this.state === 'error') {
              Button($r('app.string.retry')).onClick(() => this.onRetry())
            }
          }.width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
        } else {
          Grid() {
            ForEach(this.visibleItems(), (item: PickerMediaItem) => {
              GridItem() { this.mediaTile(item) }
            }, (item: PickerMediaItem) => `${item.id}:${item.uri}:${item.kind}:${item.title}:${this.model.position(item.id)}`)
            if (this.hasMore && this.loadingMore) {
              GridItem() { LoadingProgress().width(24).height(24) }
            }
          }.columnsTemplate('1fr 1fr 1fr').width('100%').layoutWeight(1)
            .onReachEnd(() => { if (this.hasMore && !this.loadingMore) { this.onLoadMore(); } })
        }
        if (this.showSystemPicker || this.showSourceSwitch) {
          Row() {
            if (this.showSystemPicker) {
              Button($r('app.string.photo_picker_choose_file')).onClick(() => this.onSystemPicker())
            }
            if (this.showSourceSwitch) {
              Button($r('app.string.photo_picker_choose_photo_or_video')).onClick(() => this.onSwitchSource())
            }
          }.width('100%')
        }
      }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
      if (this.showCamera) {
        Button($r('app.string.photo_picker_camera_desc')).onClick(() => this.onCamera()).margin(16)
      }
    }.width('100%').height('100%')
  }
}

@ComponentV2
export struct MediaPickerPage2 {
  private pathStack: NavPathStack = new NavPathStack();

  build() {
    NavDestination() {
      // TODO(data-layer): the standalone route awaits the media repository and picker host callbacks.
      MediaPickerContent({
        onPreview: (item: PickerMediaItem) => {
          const preview: MediaPreviewRouteParams = { content_uri: item.uri };
          this.pathStack.pushPathByName('MediaPreviewPage', preview);
        },
        onDone: (ids: string[]) => this.pathStack.pop(ids),
        onSwitchSource: () => {
          const pickerParams: EmptyRouteParams = {};
          this.pathStack.pushPathByName('MediaPickerPage', pickerParams);
        }
      })
    }.hideTitleBar(true).onReady((ctx: NavDestinationContext) => { this.pathStack = ctx.pathStack; })
  }
}
