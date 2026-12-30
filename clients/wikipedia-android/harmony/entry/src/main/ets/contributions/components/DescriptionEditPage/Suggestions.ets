import { wikiTheme } from '../../../configuration/WikiTheme'
import { tintFilter } from '../../../configuration/IconTint'
import { DescriptionEditPageViewModel } from '../../viewmodel/DescriptionEditPageViewModel'

export interface SuggestionOptions {
  model: DescriptionEditPageViewModel
  close: () => void
  select: (value: string) => void
  flag: (value: string) => void
  submit: () => void
}

@Builder
export function suggestionContent(options: SuggestionOptions) {
  Scroll() {
    Column() {
      Row() {
        Text($r('app.string.suggested_edits_article_descriptions_dialog_title')).layoutWeight(1)
          .textAlign(TextAlign.Center).fontWeight(FontWeight.Bold).fontSize(20).fontColor(wikiTheme.primary)
        Image($r('app.media.ic_close_black_24dp')).width(48).height(48).padding(12)
          .supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary))
          .accessibilityText($r('app.string.dialog_close_description')).accessibilityDescription($r('app.string.dialog_close_description')).onClick(() => options.close())
      }.width('100%')
      ForEach(options.model.suggestions, (value: string, index: number) => {
        Row() {
          Text(value).fontColor(wikiTheme.primary).fontSize(14).layoutWeight(1).padding(8)
            .border({ width: 1, color: wikiTheme.border, radius: 8 }).backgroundColor(wikiTheme.background)
            .onClick(() => options.select(value))
          Image($r('app.media.ic_report_flag')).width(48).height(48).padding(12)
            .supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary))
            .accessibilityText($r('app.string.suggested_edits_report_suggestion')).accessibilityDescription($r('app.string.suggested_edits_report_suggestion')).onClick(() => options.flag(value))
        }.width('100%').margin({ top: 8, bottom: index === 1 ? 12 : 0 })
      }, (value: string) => value)
    }.width('100%').padding({ top: 12, bottom: 12, left: 16, right: 4 })
  }.width('100%').align(Alignment.TopStart)
}

@ComponentV2
struct ReportContent {
  @Require @Param options: SuggestionOptions

  @Builder
  reason(label: Resource, index: number) {
    Row() {
      Checkbox().select(this.options.model.reasons[index]).selectedColor(wikiTheme.progressive)
        .shape(CheckBoxShape.ROUNDED_SQUARE).accessibilityText(label).accessibilityDescription(label)
        .onChange((checked: boolean) => { this.options.model.reasons[index] = checked })
      Text(label).fontSize(16).fontColor(wikiTheme.primary).layoutWeight(1).padding(16)
        .onClick(() => { this.options.model.reasons[index] = !this.options.model.reasons[index] })
    }.width('100%')
    Divider().color(wikiTheme.border).strokeWidth(1)
  }

  build() {
    Scroll() {
      Column() {
        Image($r('app.media.ic_warning_24')).width(24).height(24).margin({ top: 8, bottom: 8 })
        Text($r('app.string.suggested_edits_descriptions_report_dialog_title')).fontColor(wikiTheme.primary)
          .fontSize(20).fontWeight(FontWeight.Bold).textAlign(TextAlign.Center).margin({ top: 8, bottom: 8 })
        Divider().color(wikiTheme.border).strokeWidth(1)
        this.reason($r('app.string.suggested_edits_descriptions_not_enough_info_suggestion'), 0)
        this.reason($r('app.string.suggested_edits_descriptions_cannot_see_suggestion'), 1)
        this.reason($r('app.string.suggested_edits_inappropriate_suggestion'), 2)
        this.reason($r('app.string.suggested_edits_do_not_understand_suggestion'), 3)
        Row() {
          TextInput({ text: this.options.model.other, placeholder: $r('app.string.edit_summary_tag_other') })
            .fontSize(16).layoutWeight(1).maxLength(250).fontColor(wikiTheme.primary)
            .backgroundColor(Color.Transparent).defaultFocus(true).enterKeyType(EnterKeyType.Done)
            .onChange((v: string) => { this.options.model.other = v })
          Image($r('app.media.ic_close_black_24dp')).supportSvg2(true).colorFilter(tintFilter(wikiTheme.placeholder))
            .width(48).height(48).padding(12).accessibilityText($r('app.string.dialog_close_description')).accessibilityDescription($r('app.string.dialog_close_description'))
            .onClick(() => { this.options.model.other = '' })
        }.width('100%').backgroundColor(wikiTheme.background).margin({ top: 8 })
        Row() {
          Text($r('app.string.text_input_dialog_cancel_button_text')).fontColor(wikiTheme.progressive)
            .fontSize(14).padding(8).onClick(() => this.options.close())
          Text($r('app.string.suggested_edits_report_suggestion')).fontColor(wikiTheme.progressive)
            .fontSize(14).padding(8).onClick(() => this.options.submit())
        }.width('100%').justifyContent(FlexAlign.End).constraintSize({ minHeight: 48 })
      }.width('100%').padding(16)
    }.width('100%').align(Alignment.TopStart)
  }
}

@Builder
export function reportContent(options: SuggestionOptions) {
  ReportContent({ options: options })
}
