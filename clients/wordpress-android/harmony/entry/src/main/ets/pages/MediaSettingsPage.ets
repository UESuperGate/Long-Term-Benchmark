import { MediaSettingsPreviewRouteParams } from '../navigation/CommonRouteParams';
import { MediaSettingsArguments, MediaSettingsPageViewModel } from './viewmodel/MediaSettingsPageViewModel';

@Builder
export function MediaSettingsPageBuilder() { MediaSettingsPage() }

@ComponentV2
struct MediaSettingsInfo {
  @Param label: Resource = $r('app.string.media_edit_url_caption');
  @Param value: string = '';
  build() {
    if (this.value.length > 0) {
      Column({ space: 8 }) {
        Text(this.label).fontSize(14)
        Text(this.value).fontSize(16).textSelectable(TextSelectableMode.SELECTABLE_UNFOCUSABLE)
        Divider()
      }.width('100%').alignItems(HorizontalAlign.Start).padding({ top: 12, bottom: 12 })
    }
  }
}

/** Site/editor media metadata editor wired to MediaStoreService. */
@ComponentV2
export struct MediaSettingsPage {
  @Local private model: MediaSettingsPageViewModel = new MediaSettingsPageViewModel();
  private pathStack: NavPathStack = new NavPathStack();

  private async finish(): Promise<void> {
    const saved = await this.model.saveIfChanged();
    if (!saved) {
      return;
    }
    this.pathStack.pop({ media_local_id: this.model.mediaId, title: this.model.title,
      caption: this.model.caption, alt: this.model.alt, description: this.model.description,
      link: this.model.link, linkTargetBlank: this.model.linkTargetBlank,
      imageSize: this.model.imageSize, alignment: this.model.alignment });
  }

  private preview(): void {
    const previewParams: MediaSettingsPreviewRouteParams = {
      content_uri: this.model.url,
      media_id: this.model.mediaId,
      local_media_id: this.model.localMediaId,
      id_list: this.model.ids,
      preview_type: this.model.ids.length > 1 ? 'MULTI_MEDIA_IDS' : 'SINGLE',
      title: this.model.title,
      video_thumb: this.model.thumbnail
    };
    this.pathStack.pushPathByName('MediaPreviewPage', previewParams);
  }

  private dismissDeleteDialog(): void {
    this.model.deleteConfirm = false;
  }

  private confirmDeleteDialog(): void {
    if (this.model.operation !== 'confirm') {
      this.dismissDeleteDialog();
      return;
    }
    if (this.model.editor) {
      this.pathStack.pop({ removed: true, media_local_id: this.model.mediaId });
    } else {
      this.model.requestOperation('delete');
      this.pathStack.pop({ deleted: true, media_local_id: this.model.mediaId });
    }
    this.dismissDeleteDialog();
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.Center }) {
      Column() {
        Row() {
          Button('‹').onClick(() => { this.finish(); })
          if (this.model.type === 'video') { Text($r('app.string.media_title_video_details')).layoutWeight(1) }
          else if (this.model.type === 'audio') { Text($r('app.string.media_title_audio_details')).layoutWeight(1) }
          else if (this.model.type === 'document') { Text($r('app.string.media_title_document_details')).layoutWeight(1) }
          else { Text($r('app.string.media_title_image_details')).layoutWeight(1) }
          if (!this.model.sitePrivate && !this.model.editor) {
            Button($r('app.string.save')).onClick(() => {
              this.model.requestOperation('download');
            })
            Button($r('app.string.share_link')).onClick(() => {
              this.model.requestOperation('share');
            })
          }
          Button(this.model.editor ? $r('app.string.remove') : $r('app.string.trash'))
            .onClick(() => { this.model.operation = 'confirm'; this.model.deleteConfirm = true; })
        }.width('100%')
        Scroll() {
          Column() {
            Stack({ alignContent: Alignment.Center }) {
              if (this.model.url.length > 0) {
                Image(this.model.type === 'video' && this.model.thumbnail.length > 0 ? this.model.thumbnail : this.model.url)
                  .objectFit(ImageFit.Cover).width('100%').height(168)
              } else {
                Column().width('100%').height(168).backgroundColor($r('app.color.neutral_10'))
              }
              if (this.model.type === 'video' || this.model.type === 'audio') {
                Text('▶').fontSize(30).fontColor($r('app.color.white'))
              }
            }.width('100%').onClick(() => { this.preview(); })
            Column({ space: 12 }) {
              if (this.model.editor) {
                Text($r('app.string.media_edit_customize_card_caption')).fontWeight(FontWeight.Bold)
                Text($r('app.string.image_size'))
                Slider({ value: this.model.imageSize, min: 0, max: 3, step: 1 })
                  .onChange((value: number) => { this.model.imageSize = value; })
                Text($r('app.string.image_alignment'))
                Select([{value:'None'}, {value:'Left'}, {value:'Center'}, {value:'Right'}])
                  .selected(this.model.alignment).onSelect((index: number) => { this.model.alignment = index; })
                TextInput({ text: this.model.link, placeholder: $r('app.string.media_edit_link_text') })
                  .onChange((value: string) => { this.model.link = value; })
                Row() {
                  Checkbox().select(this.model.linkTargetBlank).onChange((checked: boolean) => { this.model.linkTargetBlank = checked; })
                  Text($r('app.string.media_edit_link_hint'))
                }
              }
              Text($r('app.string.media_edit_file_details_card_caption')).fontWeight(FontWeight.Bold)
              TextInput({ text: this.model.title, placeholder: $r('app.string.media_edit_title_text') })
                .onChange((value: string) => { this.model.title = value; })
              TextInput({ text: this.model.caption, placeholder: $r('app.string.media_edit_caption_text') })
                .onChange((value: string) => { this.model.caption = value; })
              if (this.model.type === 'image') {
                TextInput({ text: this.model.alt, placeholder: $r('app.string.media_edit_alttext_text') })
                  .onChange((value: string) => { this.model.alt = value; })
              }
              if (!this.model.editor) {
                TextArea({ text: this.model.description, placeholder: $r('app.string.media_edit_description_text') })
                  .onChange((value: string) => { this.model.description = value; })
              }
              MediaSettingsInfo({ label: $r('app.string.media_edit_url_caption'), value: this.model.url })
              MediaSettingsInfo({ label: $r('app.string.media_edit_filename_caption'), value: this.model.filename })
              MediaSettingsInfo({ label: $r('app.string.media_edit_filetype_caption'), value: this.model.filetype })
              MediaSettingsInfo({ label: $r('app.string.media_edit_file_size_caption'), value: this.model.filesize })
              if (!this.model.editor) { MediaSettingsInfo({ label: $r('app.string.media_edit_image_dimensions_caption'), value: this.model.dimensions }) }
              MediaSettingsInfo({ label: $r('app.string.media_edit_duration_caption'), value: this.model.duration })
              MediaSettingsInfo({ label: $r('app.string.media_edit_upload_date_caption'), value: this.model.uploadDate })
            }.width('100%').padding(16).alignItems(HorizontalAlign.Start)
          }.width('100%').alignItems(HorizontalAlign.Start)
        }.layoutWeight(1).align(Alignment.TopStart)
      }.width('100%').height('100%')
      if (this.model.deleteConfirm) {
        Column({ space: 16 }) {
          if (this.model.operation === 'confirm') {
            if (this.model.editor) {
              Text($r('app.string.confirm_remove_media_image'))
            } else if (this.model.type === 'video') {
              Text($r('app.string.confirm_delete_media_video'))
            } else {
              Text($r('app.string.confirm_remove_media_image'))
            }
          } else if (this.model.operation === 'share') {
            Text($r('app.string.error_media_could_not_share_media_from_device'))
          } else {
            Text($r('app.string.error_media_save'))
          }
          Row({ space: 12 }) {
            Button($r('app.string.cancel')).onClick(() => this.dismissDeleteDialog())
            Button(this.model.operation === 'confirm' ?
              (this.model.editor ? $r('app.string.remove') : $r('app.string.delete')) : $r('app.string.ok'))
              .onClick(() => this.confirmDeleteDialog())
          }
        }
        .width('80%')
        .padding(24)
        .backgroundColor($r('app.color.white'))
        .borderRadius(8)
      }
      }
    }
    .hideTitleBar(true)
    .onReady(async (ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
      await this.model.initialize((ctx.pathInfo.param ?? {}) as MediaSettingsArguments);
      if (this.model.loadFailed) {
        this.pathStack.pop();
      }
    })
  }
}
