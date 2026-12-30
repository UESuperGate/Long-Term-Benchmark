import { wikiTheme } from '../../../configuration/WikiTheme'
import { tintFilter } from '../../../configuration/IconTint'
import { SemanticSearchFeedbackContent } from '../../../configuration/components/SemanticSearchResultsScreen/SemanticSearchResultsScreen'
import { SemanticSearchFeedbackDialogViewModel } from '../../viewmodel/SemanticSearchFeedbackDialogViewModel'

@ComponentV2
export struct SemanticSearchFeedbackDialog {
  @Require @Param languageCode: string
  @Param searchIdSemantic: string = ''
  @Event onDismiss: () => void = () => {}
  @Event onClose: () => void = () => {}
  @Event onSubmit: (isPositive: boolean | undefined, feedbackText: string,
    searchIdSemantic: string) => void = () => {}
  @Local private vm: SemanticSearchFeedbackDialogViewModel = new SemanticSearchFeedbackDialogViewModel()

  private submit(isPositive: boolean | undefined, feedbackText: string): void {
    this.onSubmit(isPositive, feedbackText, this.searchIdSemantic)
    this.onDismiss()
  }

  private close(): void {
    this.onClose()
    this.onDismiss()
  }

  build() {
    Scroll() {
      Column() {
        Row() {
          Column().width(32).height(4).borderRadius(2)
            .backgroundColor(wikiTheme.inactive).hitTestBehavior(HitTestMode.None)
        }.width('100%').justifyContent(FlexAlign.Center)
          .padding({ top: 22, bottom: 22 })
        Stack({ alignContent: Alignment.TopStart }) {
          Text($r('app.string.semantic_search_feedback_dialog_title'))
            .fontSize(22).fontWeight(FontWeight.Medium).fontColor(wikiTheme.primary)
            .width('100%').height(48).textAlign(TextAlign.Center)
          Row() {
            Blank().layoutWeight(1).hitTestBehavior(HitTestMode.None)
            Image($r('app.media.ic_close_black_24dp')).supportSvg2(true)
              .colorFilter(tintFilter(wikiTheme.primary)).width(48).height(48).padding(12)
              .accessibilityText($r('app.string.semantic_search_feedback_dialog_close_button_content_description'))
              .accessibilityDescription($r('app.string.semantic_search_feedback_dialog_close_button_content_description'))
              .onClick(() => this.close())
          }.width('100%')
        }.width('100%')
        Blank().height(8)
        Column() {
          SemanticSearchFeedbackContent({ languageCode: this.languageCode, isVisible: true,
            selectedRating: this.vm.selectedRating, isInputAlwaysVisible: true,
            onRatingClick: (rating: boolean) => this.vm.selectRating(rating),
            onSubmitClick: (positive: boolean | undefined, text: string) => this.submit(positive, text) })
        }.width('100%').padding({ top: 16, bottom: 16 }).borderRadius(16)
          .backgroundColor(wikiTheme.paper)
      }.width('100%').alignItems(HorizontalAlign.Start)
    }.width('100%').align(Alignment.TopStart).backgroundColor(wikiTheme.paper)
      .direction(['ar', 'he', 'fa', 'ur', 'ps'].includes(this.languageCode) ? Direction.Rtl : Direction.Ltr)
  }
}
