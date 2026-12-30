import { common } from '@kit.AbilityKit'
import { ElementTopAppBar } from '../components/TopAppBar/TopAppBar'
import { ElementBackButton } from '../components/BackButton/BackButton'
import { ElementLocalMediaView } from '../components/LocalMediaView/LocalMediaView'
import { ElementTextComposer } from '../components/TextComposer/TextComposer'
import { ElementProgressDialog } from '../components/ProgressDialog/ProgressDialog'
import { ElementRetryDialog } from '../components/RetryDialog/RetryDialog'
import { elementTheme } from '../components/ElementTheme'
import { tintFilter } from '../components/IconTint'
import { AttachmentsPreviewPageViewModel } from './viewmodel/AttachmentsPreviewPageViewModel'
import { PreviewAttachment, AttachmentsPreviewParams } from './model/AttachmentsPreviewPage/AttachmentPreviewModels'
import { ElementAlertDialog } from './components/AlertDialog/AlertDialog'
import { VideoQualitySelectorDialog, VideoQualityPreset, VideoQualityEstimation } from './components/VideoQualitySelectorDialog/VideoQualitySelectorDialog'

@Builder
export function AttachmentsPreviewPageBuilder() { AttachmentsPreviewPage() }

@ComponentV2
export struct AttachmentsPreviewPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: AttachmentsPreviewPageViewModel = new AttachmentsPreviewPageViewModel()
  private priorThemeMode: string = 'System'

  aboutToAppear(): void {
    this.priorThemeMode = elementTheme.mode
    elementTheme.select(this.getUIContext().getHostContext() as common.UIAbilityContext, 'Dark')
  }

  aboutToDisappear(): void {
    this.vm.dispose()
    elementTheme.select(this.getUIContext().getHostContext() as common.UIAbilityContext, this.priorThemeMode)
  }

  private str(id: Resource): string {
    return this.getUIContext().getHostContext()?.resourceManager.getStringSync(id.id) ?? ''
  }

  private countLabel(): string {
    return this.getUIContext().getHostContext()?.resourceManager.getStringSync(
      $r('app.string.screen_media_upload_preview_item_count').id,
      this.vm.currentIndex + 1, this.vm.attachments.length) ?? ''
  }

  private fileSizeMessage(): string {
    return this.getUIContext().getHostContext()?.resourceManager.getStringSync(
      $r('app.string.dialog_file_too_large_to_upload_subtitle').id,
      this.vm.maxUploadSizeText) ?? ''
  }

  private back(): void {
    if (this.vm.editorOpen) { this.vm.closeEditor(); return }
    if (this.vm.sendState !== 'uploading' && this.vm.sendState !== 'done') this.pathStack.pop()
  }

  @Builder
  private backButton() {
    ElementBackButton({ uiOnClick: () => this.back() })
  }

  @Builder
  private editAction() {
    Image($r('app.media.ic_compound_crop')).width(48).height(48).padding(12).supportSvg2(true)
      .colorFilter(tintFilter($r('app.color.compound_icon_primary')))
      .accessibilityText($r('app.string.action_edit')).accessibilityDescription($r('app.string.action_edit'))
      .onClick(() => this.vm.openEditor())
  }

  @Builder
  private media(attachment: PreviewAttachment) {
    ElementLocalMediaView({ localMedia: attachment.localMedia, forPreview: true })
  }

  @Builder
  private currentMedia() {
    if (this.vm.current()) {
      ElementLocalMediaView({ localMedia: this.vm.current()!.localMedia, forPreview: true })
    }
  }

  @Builder
  private preview() {
    Stack({ alignContent: Alignment.Center }) {
      if (this.vm.attachments.length > 1) {
        Swiper() {
          ForEach(this.vm.attachments, (attachment: PreviewAttachment) => {
            this.media(attachment)
          }, (attachment: PreviewAttachment, index: number) => index.toString() + ':' + String(attachment.localMedia.uri))
        }.index(this.vm.currentIndex).loop(false).indicator(false).width('100%').height('100%')
          .onChange((index: number) => this.vm.setCurrentIndex(index))
        if (this.vm.pillVisible) {
          Text(this.countLabel()).fontSize(14).fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.compound_text_primary'))
            .padding({ left: 16, right: 16, top: 8, bottom: 8 })
            .borderRadius(16).backgroundColor($r('app.color.compound_bg_subtle_secondary'))
            .align(Alignment.Top).margin({ top: 8 })
        }
      } else if (this.vm.current()) {
        this.currentMedia()
      } else {
        // TODO(data-layer) Selected media is supplied by MessagesPage when this route opens.
        Image($r('app.media.ic_compound_image')).width(64).height(64).supportSvg2(true)
          .colorFilter(tintFilter($r('app.color.compound_icon_secondary')))
      }
    }.width('100%').layoutWeight(1)
  }

  @Builder
  private optimizer() {
    if (this.vm.showOptimization && this.vm.mimeType().startsWith('image/')) {
      Row() {
        Text($r('app.string.screen_media_upload_preview_optimize_image_quality_title'))
          .fontSize(17).fontColor($r('app.color.compound_text_primary')).layoutWeight(1)
        Toggle({ type: ToggleType.Switch, isOn: this.vm.imageOptimized })
          .height(32).onChange((value: boolean) => {
            if (value === this.vm.imageOptimized) return
            this.vm.toggleOptimization()
          })
      }.width('100%').padding({ left: 16, right: 16, top: 16, bottom: 16 })
        .onClick(() => this.vm.toggleOptimization())
    } else if (this.vm.showOptimization && this.vm.mimeType().startsWith('video/') &&
      this.vm.videoPresets.length > 0) {
      Column() {
        Text(this.vm.selectedVideoPreset).fontSize(17).fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.compound_text_primary'))
        Text($r('app.string.screen_media_upload_preview_change_video_quality_prompt'))
          .fontSize(17).fontColor($r('app.color.compound_text_secondary'))
      }.width('100%').alignItems(HorizontalAlign.Start)
        .padding({ left: 16, right: 16, top: 16, bottom: 16 })
        .onClick(() => this.vm.openVideoSelector())
    }
  }

  @Builder
  private editorAction(icon: Resource, description: Resource, action: () => void) {
    Image(icon).width(48).height(48).padding(12).supportSvg2(true)
      .colorFilter(tintFilter($r('app.color.compound_icon_primary')))
      .accessibilityText(description).accessibilityDescription(description).onClick(action)
  }

  @Builder
  private editorCloseButton() {
    ElementBackButton({ imageVector: $r('app.media.ic_compound_close'),
      contentDescription: $r('app.string.action_close'), uiOnClick: () => this.vm.closeEditor() })
  }

  @Builder
  private editor() {
    Column() {
      ElementTopAppBar({ titleStr: this.str($r('app.string.screen_image_edition_title')),
        navigationIcon: () => { this.editorCloseButton() } })
      Stack({ alignContent: Alignment.Center }) {
        if (this.vm.current()) {
          Image(String(this.vm.current()!.localMedia.uri)).objectFit(ImageFit.Contain)
            .width('100%').height('100%')
            .rotate({ angle: this.vm.rotation })
            .scale({ x: this.vm.flipX ? -1 : 1, y: this.vm.flipY ? -1 : 1 })
        }
        Row().width('80%').height('80%')
          .border({ width: 1, color: $r('app.color.compound_icon_primary') })
          .hitTestBehavior(HitTestMode.None)
      }.width('100%').layoutWeight(1).padding(20)
      Row() {
        Text($r('app.string.action_reset')).fontColor($r('app.color.compound_text_critical_primary'))
          .onClick(() => this.vm.resetEdits()).layoutWeight(1)
        this.editorAction($r('app.media.ic_compound_flip_horizontal'),
          $r('app.string.screen_image_edition_a11y_flip_image_horizontally'), () => this.vm.flipHorizontal())
        this.editorAction($r('app.media.ic_compound_rotate_left'),
          $r('app.string.screen_image_edition_a11y_rotate_to_the_left'), () => this.vm.rotate())
        this.editorAction($r('app.media.ic_compound_flip_vertical'),
          $r('app.string.screen_image_edition_a11y_flip_image_vertically'), () => this.vm.flipVertical())
        Text($r('app.string.action_save')).fontColor($r('app.color.compound_text_primary'))
          .textAlign(TextAlign.End).layoutWeight(1).onClick(async () => { await this.vm.applyEdits() })
      }.width('100%').constraintSize({ maxWidth: 360 })
        .padding({ left: 20, right: 20, top: 18, bottom: 18 })
    }.width('100%').height('100%').alignItems(HorizontalAlign.Center)
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.TopStart }) {
        if (this.vm.editorOpen) {
          this.editor()
        } else {
          Column() {
            ElementTopAppBar({ titleStr: this.str($r('app.string.screen_media_upload_preview_title')),
              navigationIcon: () => { this.backButton() },
              actions: () => { if (this.vm.canShowEditAction()) this.editAction() } })
            this.preview()
            this.optimizer()
            ElementTextComposer({ composerMode: 'Attachment', draft: this.vm.caption,
              showTextFormatting: false, onDraftChange: (value: string) => { this.vm.caption = value },
              onSendMessage: async () => { if (await this.vm.send()) this.pathStack.pop() } })
          }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
        }
        if (this.vm.applyingEdits || this.vm.sendState === 'processing' || this.vm.sendState === 'uploading') {
          ElementProgressDialog({ text: this.str(this.vm.sendState === 'uploading' ?
            $r('app.string.common_sending') : $r('app.string.common_preparing')),
            showCancelButton: !this.vm.applyingEdits,
            onDismissRequest: () => this.vm.cancelSend() })
        }
        if (this.vm.sendState === 'failure') {
          ElementRetryDialog({ content: this.str($r('app.string.common_something_went_wrong_message')),
            onDismiss: () => this.vm.cancelSend(), onRetry: async () => {
              if (await this.vm.retry()) this.pathStack.pop()
            } })
        }
        if (this.vm.fileTooLarge || this.vm.imageEditError) {
          ElementAlertDialog({ title: this.str($r('app.string.common_error')),
            content: this.str(this.vm.fileTooLarge ? $r('app.string.screen_media_upload_preview_error_too_large_message') : $r('app.string.error_unknown')),
            onDismiss: () => { this.vm.fileTooLarge = false; this.vm.imageEditError = false } })
        }
        if (this.vm.videoSelectorOpen) {
          VideoQualitySelectorDialog({ mode: 'attachment', selectedPreset: this.vm.selectedVideoPreset as VideoQualityPreset,
            videoSizeEstimations: this.vm.videoPresets.map((estimate): VideoQualityEstimation => ({
              preset: estimate.preset as VideoQualityPreset, formattedSize: estimate.formattedSize,
              canUpload: estimate.canUpload })),
            onSubmit: (preset: VideoQualityPreset) => { this.vm.selectedVideoPreset = preset; this.vm.videoSelectorOpen = false },
            onDismiss: () => { this.vm.videoSelectorOpen = false } })
        }
      }.width('100%').height('100%')
    }.hideTitleBar(true).backgroundColor(elementTheme.canvas())
      .onReady((ctx: NavDestinationContext) => {
        this.pathStack = ctx.pathStack
        this.vm.load(ctx.pathInfo.param as AttachmentsPreviewParams)
      })
  }
}
