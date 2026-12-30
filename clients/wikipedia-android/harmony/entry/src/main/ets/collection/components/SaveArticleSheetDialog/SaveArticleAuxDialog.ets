import { wikiTheme } from '../../../configuration/WikiTheme'

export interface SaveArticleAuxOptions {
  kind: 'create' | 'unsave'
  existingTitles: string[]
  cancel: () => void
  create: (title: string, description: string) => void
  unsave: () => void
}

@Builder
export function SaveArticleAuxDialogBuilder(options: SaveArticleAuxOptions) {
  SaveArticleAuxDialog({ options: options })
}

@ComponentV2
export struct SaveArticleAuxDialog {
  @Require @Param options: SaveArticleAuxOptions
  @Local private title: string = ''
  @Local private description: string = ''

  private valid(): boolean {
    const title = this.title.trim()
    return title.length > 0 && !this.options.existingTitles.includes(title)
  }

  build() {
    Column() {
      if (this.options.kind === 'unsave') {
        Text($r('app.string.reading_lists_remove_articles_confirm_dialog_title'))
          .fontSize(24).fontWeight(FontWeight.Medium).fontColor(wikiTheme.primary)
          .width('100%').padding({ top: 24, left: 24, right: 24 })
        Text($r('app.plural.reading_lists_unsave_articles_confirm_dialog_message', 1, 1))
          .fontSize(14).lineHeight(20).fontColor(wikiTheme.secondary)
          .width('100%').padding({ top: 16, left: 24, right: 24, bottom: 24 })
      } else {
        Column() {
          TextInput({ text: this.title, placeholder: $r('app.string.reading_list_name_hint') })
            .fontSize(16).fontColor(wikiTheme.primary).backgroundColor(wikiTheme.paper)
            .onChange((value: string) => { this.title = value })
          if (this.title.trim().length > 0 && this.options.existingTitles.includes(this.title.trim())) {
            Text($r('app.string.reading_list_title_exists', this.title.trim()))
              .fontSize(12).fontColor($r('app.color.red700')).margin({ top: 4 })
          }
          TextInput({ text: this.description, placeholder: $r('app.string.reading_list_description_hint') })
            .fontSize(16).fontColor(wikiTheme.primary).backgroundColor(wikiTheme.paper)
            .onChange((value: string) => { this.description = value })
            .margin({ top: 16 })
        }.width('100%').padding(16).alignItems(HorizontalAlign.Start)
      }
      Row({ space: 8 }) {
        Button(this.options.kind === 'create' ? $r('app.string.text_input_dialog_cancel_button_text') :
          $r('app.string.reading_list_delete_dialog_cancel_button_text'))
          .buttonStyle(ButtonStyleMode.TEXTUAL).fontSize(14).fontColor(wikiTheme.progressive)
          .onClick(() => this.options.cancel())
        if (this.options.kind === 'create') {
          Button($r('app.string.text_input_dialog_ok_button_text'))
            .buttonStyle(ButtonStyleMode.TEXTUAL).fontSize(14).fontColor(wikiTheme.progressive)
            .enabled(this.valid()).opacity(this.valid() ? 1 : 0.5)
            .onClick(() => this.options.create(this.title.trim(), this.description.trim()))
        } else {
          Button($r('app.string.reading_lists_remove_articles_confirm_button'))
            .buttonStyle(ButtonStyleMode.TEXTUAL).fontSize(14).fontColor(wikiTheme.progressive)
            .onClick(() => this.options.unsave())
        }
      }.width('100%').justifyContent(FlexAlign.End)
        .padding({ left: 24, right: 24, bottom: 16 })
    }.width('100%').alignItems(HorizontalAlign.Start)
  }
}
