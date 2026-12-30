import { RouteArgs } from './model/RouteArgs'
import { ElementBackButton } from '../components/BackButton/BackButton'
import { ElementTopAppBar } from '../components/TopAppBar/TopAppBar'
import { ElementOnboardingBackground } from '../components/OnboardingBackground/OnboardingBackground'
import { ElementIconTitleSubtitleMolecule } from '../components/IconTitleSubtitleMolecule/IconTitleSubtitleMolecule'
import { ElementAsyncFailure } from '../components/AsyncFailure/AsyncFailure'
import { elementTheme } from '../components/ElementTheme'
import { GalleryMediaItem, MediaGalleryPageParams } from './model/MediaGalleryPage/GalleryMediaItem'
import { MediaGalleryPageViewModel } from './viewmodel/MediaGalleryPageViewModel'
import { ElementMediaDetailsBottomSheetContent, ElementMediaDeleteConfirmationBottomSheetContent } from './components/MediaDetailsBottomSheet/MediaDetailsBottomSheet'

@Builder
export function MediaGalleryPageBuilder() { MediaGalleryPage() }

@ComponentV2
export struct MediaGalleryPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: MediaGalleryPageViewModel = new MediaGalleryPageViewModel()

  private str(id: Resource): string {
    return this.getUIContext().getHostContext()?.resourceManager.getStringSync(id.id) ?? ''
  }
  private openItem(item: GalleryMediaItem): void {
    this.pathStack.pushPathByName('MediaViewerPage', {
      eventId: item.eventId, uri: item.uri, kind: item.kind, name: item.name
    } as RouteArgs)
  }
  @Builder
  private backButton() { ElementBackButton({ uiOnClick: () => this.pathStack.pop() }) }
  @Builder
  private modeButton(mode: string, label: Resource) {
    Button(label).layoutWeight(1)
      .backgroundColor(this.vm.mode === mode ? $r('app.color.compound_bg_action_primary_rest') :
        $r('app.color.compound_bg_subtle_secondary'))
      .fontColor(this.vm.mode === mode ? $r('app.color.compound_text_on_solid_primary') :
        $r('app.color.compound_text_primary'))
      .onClick(() => this.vm.changeMode(mode))
  }
  @Builder
  private emptyState() {
    Stack({ alignContent: Alignment.TopStart }) {
      ElementOnboardingBackground()
      Column() {
        ElementIconTitleSubtitleMolecule({
          iconStyle: this.vm.mode === 'images' ? $r('app.media.ic_compound_image') : $r('app.media.ic_compound_files'),
          title: this.str(this.vm.mode === 'images' ? $r('app.string.screen_media_browser_media_empty_state_title') :
            $r('app.string.screen_media_browser_files_empty_state_title')),
          subTitle: this.str(this.vm.mode === 'images' ? $r('app.string.screen_media_browser_media_empty_state_subtitle') :
            $r('app.string.screen_media_browser_files_empty_state_subtitle'))
        })
      }.width('100%').padding({ left: 24, right: 24, top: 68 })
    }.width('100%').layoutWeight(1)
  }
  @Builder
  private loadingState() {
    Stack({ alignContent: Alignment.TopStart }) {
      ElementOnboardingBackground()
      Column({ space: 16 }) {
        LoadingProgress().width(32).height(32)
        Text(this.vm.mode === 'images' ? $r('app.string.screen_media_browser_list_loading_media') :
          $r('app.string.screen_media_browser_list_loading_files'))
          .fontSize(16).fontColor($r('app.color.compound_text_primary'))
      }.width('100%').alignItems(HorizontalAlign.Center).padding({ left: 24, right: 24, top: 72 })
    }.width('100%').layoutWeight(1)
  }
  @Builder
  private gridItem(item: GalleryMediaItem) {
    if (item.kind === 'date') {
      Text(item.date ?? '').fontSize(14).fontColor($r('app.color.compound_text_secondary'))
        .width('100%').padding({ top: 16, bottom: 8 })
    } else if (item.kind === 'loading') {
      LoadingProgress().width(24).height(24)
    } else if (item.validation === 'unknown') {
      Stack() { LoadingProgress().width(24).height(24) }
        .width('100%').aspectRatio(1).backgroundColor($r('app.color.compound_bg_subtle_secondary'))
    } else if (item.validation === 'invalid') {
      Stack() { Image($r('app.media.ic_compound_error')).width(24).height(24) }
        .width('100%').aspectRatio(1).backgroundColor($r('app.color.compound_bg_critical_subtle'))
        .onClick(() => this.openItem(item))
    } else {
      Stack({ alignContent: Alignment.TopStart }) {
        Image(item.thumbnail || item.uri || $r('app.media.sample_map'))
          .width('100%').height('100%').objectFit(ImageFit.Cover)
        if (item.kind === 'video') {
          Image($r('app.media.ic_compound_play_solid')).width(24).height(24).align(Alignment.Center)
        }
      }.width('100%').aspectRatio(1)
        .gesture(GestureGroup(GestureMode.Exclusive,
          LongPressGesture().onAction(() => this.vm.showInfo(item.id)),
          TapGesture().onAction(() => this.openItem(item))))
    }
  }
  @Builder
  private imageGrid() {
    Grid() {
      ForEach(this.vm.items(), (item: GalleryMediaItem) => {
        if (item.kind === 'date' || item.kind === 'loading') {
          GridItem() { this.gridItem(item) }.columnStart(0).columnEnd(3)
            .onAppear(() => { if (item === this.vm.items()[this.vm.items().length - 1]) this.vm.loadMore() })
        } else {
          GridItem() { this.gridItem(item) }
            .onAppear(() => { if (item === this.vm.items()[this.vm.items().length - 1]) this.vm.loadMore() })
        }
      }, (item: GalleryMediaItem) => [item.id, item.kind, item.date ?? '', item.uri ?? '',
        item.validation ?? '', item.thumbnail ?? '', item.name ?? '', item.subtitle ?? ''].join(':'))
    }.columnsTemplate('1fr 1fr 1fr 1fr').columnsGap(4).rowsGap(4)
      .width('100%').layoutWeight(1).padding({ left: 16, right: 16 })
  }
  @Builder
  private fileRow(item: GalleryMediaItem) {
    if (item.kind === 'date') {
      Text(item.date ?? '').fontSize(14).fontColor($r('app.color.compound_text_secondary'))
        .padding({ left: 16, right: 16, top: 16, bottom: 8 })
    } else if (item.kind === 'loading') {
      Row() { LoadingProgress().width(24).height(24) }
        .width('100%').justifyContent(FlexAlign.Center).padding(8)
    } else {
      Row({ space: 12 }) {
        Image(item.kind === 'audio' || item.kind === 'voice' ? $r('app.media.ic_compound_audio') :
          $r('app.media.ic_compound_document')).width(24).height(24)
        Column({ space: 4 }) {
          Text(item.name ?? '').fontSize(16).fontColor($r('app.color.compound_text_primary'))
          if (item.subtitle) {
            Text(item.subtitle).fontSize(14).fontColor($r('app.color.compound_text_secondary'))
          }
        }.layoutWeight(1).alignItems(HorizontalAlign.Start)
      }.width('100%').padding({ left: 16, right: 16, top: 12, bottom: 12 })
        .gesture(GestureGroup(GestureMode.Exclusive,
          LongPressGesture().onAction(() => this.vm.showInfo(item.id)),
          TapGesture().onAction(() => this.openItem(item))))
    }
  }
  @Builder
  private fileList() {
    List() {
      ForEach(this.vm.items(), (item: GalleryMediaItem) => {
        ListItem() { this.fileRow(item) }
          .onAppear(() => { if (item === this.vm.items()[this.vm.items().length - 1]) this.vm.loadMore() })
      }, (item: GalleryMediaItem) => [item.id, item.kind, item.name ?? '', item.date ?? '',
        item.subtitle ?? '', item.validation ?? '', item.uri ?? ''].join(':'))
    }.width('100%').layoutWeight(1)
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.TopStart }) {
        Column({ space: 2 }) {
          ElementTopAppBar({ titleStr: this.vm.roomName, navigationIcon: () => { this.backButton() } })
          if (this.vm.error) {
            Text($r('app.string.error_unknown')).fontSize(14)
              .fontColor($r('app.color.compound_text_critical_primary')).padding(8)
          }
          Row() {
            this.modeButton('images', $r('app.string.screen_media_browser_list_mode_media'))
            this.modeButton('files', $r('app.string.screen_media_browser_list_mode_files'))
          }.width('100%').padding({ left: 16, right: 16 })
          if (this.vm.state === 'loading') {
            this.loadingState()
          } else if (this.vm.state === 'failure') {
            ElementAsyncFailure({ throwable: new Error(this.str($r('app.string.error_unknown'))) })
          } else if (this.vm.items().length === 0) {
            this.emptyState()
          } else if (this.vm.mode === 'images') {
            this.imageGrid()
          } else {
            this.fileList()
          }
        }.width('100%').height('100%')
        if ((this.vm.showDetails || this.vm.showDeleteConfirmation) && this.vm.selectedItemId) {
          Stack({ alignContent: Alignment.Bottom }) {
            Row().width('100%').height('100%').backgroundColor($r('app.color.mtrl_scrim_color'))
              .onClick(() => { this.vm.showDetails = false; this.vm.showDeleteConfirmation = false })
            if (this.vm.showDeleteConfirmation) {
              ElementMediaDeleteConfirmationBottomSheetContent({ eventId: this.vm.selectedItemId,
                info: { filename: this.vm.selected()?.name ?? '', mimeType: '', formattedFileSize: '' },
                onDelete: (_id: string) => this.vm.act('delete'),
                onDismiss: () => { this.vm.showDeleteConfirmation = false } })
            } else {
            ElementMediaDetailsBottomSheetContent({ eventId: this.vm.selectedItemId, canDelete: this.vm.canDeleteSelected(),
              fromGallery: true, info: { filename: this.vm.items().find((item: GalleryMediaItem) => item.id === this.vm.selectedItemId)?.name ?? '',
                mimeType: '', formattedFileSize: '' },
              onViewInTimeline: (id: string) => { this.vm.showDetails = false; this.pathStack.pushPathByName('MessagesPage', { eventId: id } as RouteArgs) },
              onForward: (id: string) => { this.vm.showDetails = false; this.pathStack.pushPathByName('ForwardPage', { eventId: id } as RouteArgs) },
              onShare: (_id: string) => this.vm.act('share'),
              onDownload: (_id: string) => this.vm.act('save'),
              onOpenWith: (_id: string) => this.vm.act('openWith'),
              onRequestDelete: (_id: string) => { this.vm.showDetails = false; this.vm.showDeleteConfirmation = true } })
            }
          }.width('100%').height('100%').hitTestBehavior(HitTestMode.Block)
        }
      }.width('100%').height('100%')
    }.hideTitleBar(true).backgroundColor(elementTheme.canvas())
      .onReady((ctx: NavDestinationContext) => {
        this.pathStack = ctx.pathStack
        this.vm.load(ctx.pathInfo.param as MediaGalleryPageParams)
      })
  }
}
