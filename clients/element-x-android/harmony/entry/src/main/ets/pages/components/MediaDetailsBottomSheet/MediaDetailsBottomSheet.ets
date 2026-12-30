import { ElementModalBottomSheetContent } from '../ModalBottomSheet/ModalBottomSheet'
import { ElementAvatar } from '../../../components/Avatar/Avatar'
import { ElementButton } from '../../../components/Button/Button'
import { tintFilter } from '../../../components/IconTint'
import { MediaDetailsInfo } from '../../model/MediaDetailsBottomSheet/MediaDetailsInfo'

interface MediaSectionArgs { title: Resource; value: string }
interface MediaActionArgs { icon: Resource; text: Resource; action: () => void; destructive?: boolean }

// libraries/mediaviewer/impl/src/main/kotlin/io/element/android/libraries/mediaviewer/impl/details/MediaDetailsBottomSheet.kt:59
@ComponentV2
export struct ElementMediaDetailsBottomSheetContent {
  @Param eventId?: string = undefined
  @Param fromGallery: boolean = false
  @Param canDelete: boolean = false
  @Param info: MediaDetailsInfo = { filename: '', mimeType: '', formattedFileSize: '' }
  @Event onViewInTimeline: (eventId: string) => void = () => {}
  @Event onShare: (eventId: string) => void = () => {}
  @Event onForward: (eventId: string) => void = () => {}
  @Event onDownload: (eventId: string) => void = () => {}
  @Event onOpenWith: (eventId: string) => void = () => {}
  @Event onRequestDelete: (eventId: string) => void = () => {}

  @Builder
  private section(args: MediaSectionArgs) {
    Column({ space: 8 }) {
      Text(args.title).fontSize(14).fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.compound_text_secondary'))
      Text(args.value).fontSize(17).fontColor($r('app.color.compound_text_primary'))
    }.width('100%').alignItems(HorizontalAlign.Start)
      .padding({ left: 16, right: 16, top: 8, bottom: 8 })
  }

  @Builder
  private sender() {
    Column({ space: 8 }) {
      Text($r('app.string.screen_media_details_uploaded_by')).fontSize(14)
        .fontWeight(FontWeight.Medium).fontColor($r('app.color.compound_text_secondary'))
      Row({ space: 8 }) {
        ElementAvatar({ avatarData: { id: this.info.senderId ?? '@Alice:domain',
          name: this.info.senderName, url: this.info.senderAvatar, size: 40 }, avatarType: 'User' })
        Column() {
          Text(this.info.senderName ?? this.info.senderId ?? '').fontSize(14).fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.compound_text_primary')).maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
          if (this.info.senderName) {
            Text(this.info.senderId ?? '').fontSize(14)
              .fontColor($r('app.color.compound_text_secondary')).maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
          }
        }.layoutWeight(1).alignItems(HorizontalAlign.Start)
      }.width('100%')
    }.width('100%').alignItems(HorizontalAlign.Start)
      .padding({ left: 16, right: 16, top: 8, bottom: 8 })
  }

  @Builder
  private action(args: MediaActionArgs) {
    Row({ space: 16 }) {
      Image(args.icon).width(24).height(24).supportSvg2(true).colorFilter(tintFilter(args.destructive ?
        $r('app.color.compound_icon_critical_primary') : $r('app.color.compound_icon_primary')))
      Text(args.text).fontSize(16).fontColor(args.destructive ?
        $r('app.color.compound_text_critical_primary') : $r('app.color.compound_text_primary'))
    }.width('100%').height(56).padding({ left: 24, right: 24 }).onClick(args.action)
  }

  @Builder
  private details() {
    Scroll() {
      Column() {
        Text($r('app.string.screen_media_details_title')).fontSize(17).fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.compound_text_primary'))
          .padding({ left: 16, right: 16, top: 16, bottom: 8 })
        this.sender()
        this.section({ title: $r('app.string.screen_media_details_uploaded_on'), value: this.info.dateSentFull ?? '' })
        this.section({ title: $r('app.string.screen_media_details_filename'), value: this.info.filename })
        this.section({ title: $r('app.string.screen_media_details_file_format'),
          value: `${this.info.mimeType} · ${this.info.formattedFileSize}` })
        Blank().height(16)
        if (this.eventId) {
      Divider().color($r('app.color.compound_border_disabled'))
          this.action({ icon: this.info.mimeType === 'application/vnd.android.package-archive' ?
            $r('app.media.ic_apk_install') : $r('app.media.ic_compound_pop_out'),
            text: this.info.mimeType === 'application/vnd.android.package-archive' ?
              $r('app.string.common_install_apk_android') : $r('app.string.action_open_with'),
            action: () => this.onOpenWith(this.eventId ?? '') })
          this.action({ icon: $r('app.media.ic_compound_visibility_on'), text: $r('app.string.action_view_in_timeline'),
            action: () => this.onViewInTimeline(this.eventId ?? '') })
          if (this.fromGallery) {
            this.action({ icon: $r('app.media.ic_compound_share_android'), text: $r('app.string.action_share'),
              action: () => this.onShare(this.eventId ?? '') })
            this.action({ icon: $r('app.media.ic_compound_download'), text: $r('app.string.action_download'),
              action: () => this.onDownload(this.eventId ?? '') })
          }
          this.action({ icon: $r('app.media.ic_compound_forward'), text: $r('app.string.action_forward'),
            action: () => this.onForward(this.eventId ?? '') })
          if (this.canDelete) {
      Divider().color($r('app.color.compound_border_disabled'))
            this.action({ icon: $r('app.media.ic_compound_delete'), text: $r('app.string.action_delete_file'),
              action: () => this.onRequestDelete(this.eventId ?? ''), destructive: true })
          }
        }
        Blank().height(16)
      }.width('100%').alignItems(HorizontalAlign.Start)
    }.width('100%').align(Alignment.TopStart)
  }

  build() {
    ElementModalBottomSheetContent({ scrollable: false, content: (): void => this.details() })
  }
}

// libraries/mediaviewer/impl/src/main/kotlin/io/element/android/libraries/mediaviewer/impl/details/MediaDeleteConfirmationBottomSheet.kt:54
@ComponentV2
export struct ElementMediaDeleteConfirmationBottomSheetContent {
  @Param eventId: string = ''
  @Param info: MediaDetailsInfo = { filename: '', mimeType: '', formattedFileSize: '' }
  @Event onDelete: (eventId: string) => void = () => {}
  @Event onDismiss: () => void = () => {}

  @Builder
  private confirmContent() {
    Scroll() {
      Column() {
        Image($r('app.media.ic_compound_delete')).width(64).height(64).supportSvg2(true)
          .colorFilter(tintFilter($r('app.color.compound_icon_critical_primary')))
          .margin({ top: 16 })
        Text($r('app.string.screen_media_browser_delete_confirmation_title')).fontSize(24)
          .fontWeight(FontWeight.Bold).fontColor($r('app.color.compound_text_primary'))
          .textAlign(TextAlign.Center).margin({ top: 12 })
        Text($r('app.string.screen_media_browser_delete_confirmation_subtitle')).fontSize(16)
          .fontColor($r('app.color.compound_text_secondary')).textAlign(TextAlign.Center)
          .margin({ top: 8 })
        Blank().height(16)
        Row({ space: 12 }) {
          if (this.info.thumbnailUrl) {
            Image(this.info.thumbnailUrl).width(40).height(40).objectFit(ImageFit.Cover)
          } else {
            Image($r('app.media.ic_compound_attachment')).width(40).height(40).supportSvg2(true)
          }
          Column() {
            Text(this.info.filename).fontSize(17).fontColor($r('app.color.compound_text_primary'))
              .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
            Text(`${this.info.mimeType} · ${this.info.formattedFileSize}`).fontSize(14)
              .fontColor($r('app.color.compound_text_secondary')).maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
          }.layoutWeight(1).alignItems(HorizontalAlign.Start)
        }.width('100%').padding({ left: 8, right: 8 })
        ElementButton({ text: $r('app.string.action_remove'), fullWidth: true, destructive: true,
          uiOnClick: () => this.onDelete(this.eventId) }).margin({ top: 40 })
        ElementButton({ text: $r('app.string.action_cancel'), fullWidth: true, variant: 'Text',
          uiOnClick: () => this.onDismiss() }).margin({ top: 16, bottom: 16 })
      }.width('100%').alignItems(HorizontalAlign.Center).padding({ left: 16, right: 16 })
    }.width('100%').align(Alignment.TopStart)
  }

  build() {
    ElementModalBottomSheetContent({ scrollable: false, content: (): void => this.confirmContent() })
  }
}
