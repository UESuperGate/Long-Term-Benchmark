import { RouteArgs } from './model/RouteArgs'
import { ElementBackButton } from '../components/BackButton/BackButton'
import { ElementRetryDialog } from '../components/RetryDialog/RetryDialog'
import { ElementIconTitleSubtitleMolecule } from '../components/IconTitleSubtitleMolecule/IconTitleSubtitleMolecule'
import { elementTheme } from '../components/ElementTheme'
import { MediaViewerItem, MediaViewerPageParams } from './model/MediaViewerPage/MediaViewerItem'
import { MediaViewerPageViewModel } from './viewmodel/MediaViewerPageViewModel'
import { ElementMediaDetailsBottomSheetContent, ElementMediaDeleteConfirmationBottomSheetContent } from './components/MediaDetailsBottomSheet/MediaDetailsBottomSheet'
import { ElementAsyncLoading } from '../components/AsyncLoading/AsyncLoading'
import { ElementDefaultLocalMediaRenderer } from '../components/DefaultLocalMediaRenderer/DefaultLocalMediaRenderer'
import { ElementTextFileViewer } from '../components/TextFileViewer/TextFileViewer'

@Builder
export function MediaViewerPageBuilder() { MediaViewerPage() }

@ComponentV2
export struct MediaViewerPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: MediaViewerPageViewModel = new MediaViewerPageViewModel()
  @Local deleteRequested: boolean = false

  private str(id: Resource): string {
    return this.getUIContext().getHostContext()?.resourceManager.getStringSync(id.id) ?? ''
  }

  @Builder
  private actionIcon(icon: Resource, label: Resource, action: () => void) {
    Button({ type: ButtonType.Normal }) {
      Image(icon).width(24).height(24).supportSvg2(true)
    }.width(48).height(48).backgroundColor(Color.Transparent)
      .accessibilityDescription(this.str(label)).onClick(action)
  }

  @Builder
  private topBar() {
    Row() {
      ElementBackButton({ uiOnClick: () => { this.vm.cancel(); this.pathStack.pop() } })
      Column({ space: 2 }) {
        Text(this.vm.current()?.senderName ?? '').fontSize(16).fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.compound_text_primary')).maxLines(1)
        Text(this.vm.current()?.dateSent ?? '').fontSize(14).fontColor($r('app.color.compound_text_primary'))
          .maxLines(1)
      }.layoutWeight(1).alignItems(HorizontalAlign.Start)
      if (this.vm.current()?.loadState !== 'loading' && this.vm.current()?.loadState !== 'failure') {
        this.actionIcon($r('app.media.ic_compound_share_android'), $r('app.string.action_share'), () => this.vm.share())
        this.actionIcon($r('app.media.ic_compound_download'), $r('app.string.action_download'), () => this.vm.save())
        if (this.vm.canShowInfo) {
          this.actionIcon($r('app.media.ic_compound_info'), $r('app.string.a11y_view_details'), () => {
            this.vm.showDetails = true
          })
        }
      }
    }.width('100%').height(64).padding({ left: 8, right: 4 })
        .backgroundColor($r('app.color.compound_bg_canvas_default'))
  }

  @Builder
  private media(item: MediaViewerItem) {
    Stack({ alignContent: Alignment.Center }) {
      if (item.validation === 'loading' || item.loadState === 'loading') {
        LoadingProgress().width(32).height(32)
      } else if (item.validation === 'invalid') {
        ElementIconTitleSubtitleMolecule({
          iconStyle: $r('app.media.ic_compound_error'),
          title: this.str($r('app.string.content_scanner_unsafe_title')),
          subTitle: this.str($r('app.string.content_scanner_unsafe_message'))
        })
      } else if (item.loadState === 'failure') {
        ElementIconTitleSubtitleMolecule({
          iconStyle: $r('app.media.ic_compound_error'),
          title: this.str($r('app.string.common_something_went_wrong')),
          subTitle: this.str($r('app.string.common_something_went_wrong_message'))
        })
        Button($r('app.string.action_retry')).align(Alignment.Bottom).margin({ bottom: 20 })
          .onClick(() => { this.vm.showRetry = true })
      } else if (item.kind === 'local' && item.uri) {
        ElementDefaultLocalMediaRenderer({ localMedia: { uri: item.uri,
          info: { filename: item.name ?? '', mimeType: '', formattedFileSize: '', fileExtension: '' } } })
      } else if (item.kind === 'text') {
        ElementTextFileViewer({ lines: (item.caption ?? '').split('\n') })
      } else if (item.kind === 'image' && item.uri) {
        Image(item.uri).width('100%').height('100%').objectFit(ImageFit.Contain)
          .onClick(() => this.vm.toggleOverlay())
      } else if (item.kind === 'video' && item.uri) {
        Image(item.thumbnail || item.uri).width('100%').height('100%').objectFit(ImageFit.Contain)
          .onClick(() => this.vm.toggleOverlay())
        Image($r('app.media.ic_compound_play_solid')).width(48).height(48)
      } else if (item.kind === 'audio' || item.kind === 'voice') {
        Column({ space: 16 }) {
          Image($r('app.media.ic_compound_audio')).width(48).height(48)
          Text(item.name ?? '').fontSize(16).fontColor($r('app.color.compound_text_primary'))
          Button($r('app.string.action_open_with')).onClick(() => this.vm.openWith())
        }.alignItems(HorizontalAlign.Center)
      } else {
        Column({ space: 16 }) {
          Image($r('app.media.ic_compound_document')).width(48).height(48)
          Text(item.name ?? '').fontSize(16).fontColor($r('app.color.compound_text_primary'))
          Button($r('app.string.action_open_with')).onClick(() => this.vm.openWith())
        }.alignItems(HorizontalAlign.Center)
      }
    }.width('100%').height('100%')
  }

  @Builder
  private content() {
    if (this.vm.state === 'loading') {
      Stack() { ElementAsyncLoading() }
        .width('100%').layoutWeight(1)
    } else if (this.vm.state === 'failure') {
      Stack() {
        ElementIconTitleSubtitleMolecule({
          iconStyle: $r('app.media.ic_compound_error'),
          title: this.str($r('app.string.common_something_went_wrong')),
          subTitle: this.str($r('app.string.common_something_went_wrong_message'))
        })
      }.width('100%').layoutWeight(1)
    } else {
      Swiper() {
        ForEach(this.vm.items, (item: MediaViewerItem) => {
          this.media(item)
        }, (item: MediaViewerItem, index: number) => [item.eventId ?? item.uri ?? '', String(index),
          item.kind ?? '', item.name ?? '', item.caption ?? '', item.thumbnail ?? '',
          item.loadState ?? '', item.validation ?? ''].join(':'))
      }.index(this.vm.currentIndex).onChange((index: number) => this.vm.navigate(index))
        .indicator(false).width('100%').layoutWeight(1)
    }
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.TopStart }) {
        Column() {
          if (this.vm.overlayVisible) { this.topBar() }
          if (this.vm.actionError) {
            Text($r('app.string.error_unknown')).fontSize(14)
              .fontColor($r('app.color.compound_text_critical_primary')).padding(8)
          }
          this.content()
          if (this.vm.overlayVisible && this.vm.current()?.caption) {
            Scroll() {
              Text(this.vm.current()?.caption ?? '').fontSize(16)
                .fontColor($r('app.color.compound_text_primary')).padding(16)
    }.width('100%').height(200).align(Alignment.TopStart).backgroundColor($r('app.color.compound_bg_canvas_default'))
          }
        }.width('100%').height('100%')
        if (this.vm.showRetry) {
          ElementRetryDialog({
            content: this.str($r('app.string.error_unknown')),
            onRetry: () => this.vm.retry(),
            onDismiss: () => { this.vm.showRetry = false }
          })
        }
        if (this.vm.showDetails) {
          Stack({ alignContent: Alignment.Bottom }) {
            Row().width('100%').height('100%').backgroundColor($r('app.color.mtrl_scrim_color'))
              .onClick(() => { this.vm.showDetails = false; this.deleteRequested = false })
            if (this.deleteRequested) {
              ElementMediaDeleteConfirmationBottomSheetContent({ eventId: this.vm.current()?.eventId ?? '',
                info: { filename: this.vm.current()?.name ?? '', mimeType: this.vm.current()?.kind ?? '',
                  formattedFileSize: '', dateSentFull: this.vm.current()?.dateSent,
                  senderName: this.vm.current()?.senderName, thumbnailUrl: this.vm.current()?.thumbnail },
                onDelete: async (_id: string) => {
                  await this.vm.delete()
                  if (!this.vm.actionError) { this.vm.showDetails = false; this.deleteRequested = false }
                },
                onDismiss: () => { this.deleteRequested = false } })
            } else {
              ElementMediaDetailsBottomSheetContent({ eventId: this.vm.current()?.eventId,
                canDelete: this.vm.canDeleteCurrent(),
                info: { filename: this.vm.current()?.name ?? '', mimeType: this.vm.current()?.kind ?? '',
                  formattedFileSize: '', dateSentFull: this.vm.current()?.dateSent,
                  senderName: this.vm.current()?.senderName, thumbnailUrl: this.vm.current()?.thumbnail },
                onViewInTimeline: (_id: string) => { this.vm.showDetails = false; this.pathStack.pop() },
                onForward: (id: string) => { this.vm.showDetails = false; this.pathStack.pushPathByName('ForwardPage', { eventId: id } as RouteArgs) },
                onShare: (_id: string) => this.vm.share(),
                onDownload: (_id: string) => this.vm.save(),
                onOpenWith: (_id: string) => this.vm.openWith(),
                onRequestDelete: (_id: string) => { this.deleteRequested = true } })
            }
          }.width('100%').height('100%').hitTestBehavior(HitTestMode.Block)
        }
      }.width('100%').height('100%')
    }.hideTitleBar(true).backgroundColor(elementTheme.canvas())
      .onReady((ctx: NavDestinationContext) => {
        this.pathStack = ctx.pathStack
        this.vm.load(ctx.pathInfo.param as MediaViewerPageParams)
      })
  }
}
