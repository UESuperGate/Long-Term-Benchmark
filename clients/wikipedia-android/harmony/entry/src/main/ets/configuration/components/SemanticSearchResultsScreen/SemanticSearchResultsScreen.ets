import { wikiTheme } from '../../WikiTheme'
import { tintFilter } from '../../IconTint'
import { WikiErrorView } from '../WikiErrorView/WikiErrorView'
import { HtmlText } from '../HtmlText/HtmlText'
import { WikiCard } from '../WikiCard/WikiCard'
import { AppButton } from '../AppButton/AppButton'
import { SemanticSearchState, WikiSearchResult } from './SemanticSearchResultsScreenModels'

@ComponentV2
export struct SemanticSearchFeedbackContent {
  @Param languageCode: string = ''
  @Param isVisible: boolean = true
  @Param selectedRating: boolean | undefined = undefined
  @Param isInputAlwaysVisible: boolean = false
  @Event onRatingClick: (rating: boolean) => void = () => {}
  @Event onSubmitClick: (positive: boolean | undefined, text: string) => void = () => {}
  @Local private feedback: string = ''

  @Builder
  ratingIcon(up: boolean) {
    Image(up ? (this.selectedRating === true ? $r('app.media.ic_thumb_up_filled') : $r('app.media.ic_thumb_up')) :
      (this.selectedRating === false ? $r('app.media.ic_thumb_down_filled') : $r('app.media.ic_thumb_down')))
      .width(48).height(48).padding(12).supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary))
      .accessibilityText(up ? $r('app.string.semantic_search_results_feedback_thumb_up_content_description') :
        $r('app.string.semantic_search_results_feedback_thumb_down_content_description'))
          .accessibilityDescription(up ? $r('app.string.semantic_search_results_feedback_thumb_up_content_description') :
        $r('app.string.semantic_search_results_feedback_thumb_down_content_description'))
      .onClick(() => this.onRatingClick(up))
  }

  build() {
    Column() {
      if (this.isVisible) {
        Row() {
          Text($r('app.string.semantic_search_results_feedback_title')).fontSize(14).fontColor(wikiTheme.primary).layoutWeight(1)
          this.ratingIcon(true)
          this.ratingIcon(false)
        }.padding({ left: 16, right: 4, top: 4, bottom: 4 }).width('100%')
        if (this.isInputAlwaysVisible || this.selectedRating !== undefined) {
          Column({ space: 16 }) {
            TextArea({ text: this.feedback, placeholder: $r('app.string.semantic_search_results_feedback_input_hint') })
              .maxLength(230).maxLines(4).backgroundColor(wikiTheme.paper).fontColor(wikiTheme.primary)
              .border({ width: 1, color: wikiTheme.secondary, radius: 4 }).onChange((value: string) => { this.feedback = value })
            AppButton({ isEnabled: this.selectedRating !== undefined, action: () => {
              this.getUIContext().getFocusController().clearFocus()
              this.onSubmitClick(this.selectedRating, this.feedback.trim())
            } }) {
              Text($r('app.string.semantic_search_results_feedback_submit_button_text')).fontSize(16).fontColor(wikiTheme.paper)
                .width('100%').textAlign(TextAlign.Center).constraintSize({ minHeight: 32 })
            }
          }.padding({ top: 8, left: 16, right: 16, bottom: 16 }).transition(TransitionEffect.OPACITY)
        }
      }
    }.width('100%').direction(this.languageCode === 'ar' ? Direction.Rtl : Direction.Ltr)
  }
}

interface MetadataLabel {
  icon: Resource
  label: Resource
}

@ComponentV2
export struct SemanticSearchResultCard {
  @Require @Param item: WikiSearchResult
  @Param languageCode: string = ''
  @Param preview: boolean = false
  @Event onItemClick?: () => void

  private article(): string {
    return [this.item.pageTitle.displayText ?? this.item.pageTitle.text, this.item.sectionTitle ?? '']
      .filter((part: string) => part.trim().length > 0).join(' | ')
  }

  private month(): string {
    const date = this.item.lastUpdated ? new Date(this.item.lastUpdated) : new Date()
    return date.toLocaleDateString(this.languageCode, { month: 'long', year: 'numeric' })
  }

  @Builder
  metadata(data: MetadataLabel) {
    Row({ space: 4 }) {
      Image(data.icon).width(15).height(15).supportSvg2(true).colorFilter(tintFilter(wikiTheme.secondary))
      Text(data.label).fontSize(12).fontColor(wikiTheme.secondary)
    }.margin({ right: 16, top: 4 })
  }

  build() {
    WikiCard({ containerColor: wikiTheme.background, borderOptions: { width: 1, color: wikiTheme.border },
      elevation: 0, shape: 16, action: this.onItemClick }) {
      Column() {
        Stack({ alignContent: Alignment.TopStart }) {
          Text(this.languageCode === 'ja' ? '『' : this.languageCode === 'ar' ? '❞' : '«')
            .fontSize(24).fontColor(wikiTheme.primary).offset({ y: -8 })
          HtmlText({ text: '\u00a0'.repeat(this.languageCode === 'ja' ? 7 : 5) + (this.item.snippet ?? ''),
            style: { size: 14 }, maxLines: 8 })
        }.width('100%').margin({ bottom: 4 })
        if (!this.preview) {
          Text($r('app.string.semantic_search_results_read_in_article_label')).fontSize(13)
            .fontWeight(FontWeight.Medium).fontColor(wikiTheme.secondary)
        }
        Row({ space: 8 }) {
          if (this.item.pageTitle.thumbUrl) {
            Image(this.item.pageTitle.thumbUrl).width(32).height(32).borderRadius(8).objectFit(ImageFit.Cover)
              .backgroundColor(wikiTheme.border)
          }
          Column() {
            HtmlText({ text: this.article(), style: { size: 12 }, maxLines: 2 })
          }.layoutWeight(1).alignItems(HorizontalAlign.Start)
        }.width('100%').margin({ top: 16, bottom: 8 })
        Divider().strokeWidth(1).color(wikiTheme.border)
        Flex({ wrap: FlexWrap.Wrap }) {
          this.metadata({ icon: $r('app.media.ic_group_24dp'), label: $r('app.plural.semantic_search_result_contributors',
            this.item.editCounts ?? 0, this.item.editCounts ?? 0) })
          if (this.languageCode === 'ar') {
            this.metadata({ icon: $r('app.media.ic_schedule_24dp'), label: $r('app.string.semantic_search_results_last_updated_label', this.month()) })
          } else {
            this.metadata({ icon: $r('app.media.ic_references_24dp'), label: $r('app.plural.semantic_search_result_references',
              this.item.referenceCounts ?? 0, this.item.referenceCounts ?? 0) })
          }
        }.margin({ top: 4 })
      }.width('100%').padding({ top: 16, left: 16, right: 16, bottom: 8 }).alignItems(HorizontalAlign.Start)
    }
  }
}

@ComponentV2
export struct SemanticBadge {
  build() {
    Row({ space: 2 }) {
      Image($r('app.media.ic_experiment_24dp')).width(24).height(24).supportSvg2(true).colorFilter(tintFilter(wikiTheme.secondary))
      Text($r('app.string.semantic_search_beta_label')).fontSize(11).fontWeight(FontWeight.Medium).fontColor(wikiTheme.primary)
    }.padding({ left: 8, right: 8, top: 4, bottom: 4 }).border({ color: wikiTheme.border, width: 1, radius: 16 })
  }
}

@ComponentV2
export struct SemanticSearchResultsScreen {
  @Require @Param viewModel: SemanticSearchState
  @Event onItemClick: (item: WikiSearchResult) => void = () => {}
  @Event onCloseClick: () => void = () => {}
  @Event onFeedbackSubmit: (isPositive: boolean | undefined, feedbackText: string) => void = () => {}
  @Event onLoading: (loadingType: string) => void = () => {}
  @Event onRetry: () => void = () => {}
  @Local private chosen?: boolean
  @Local private submitted: boolean = false
  @Local private pulse: number = 1

  aboutToAppear(): void {
    this.chosen = this.viewModel.selectedRating
    this.onLoading(this.viewModel.loadingType)
  }

  @Monitor('viewModel.loadingType')
  changed(): void {
    this.onLoading(this.viewModel.loadingType)
  }

  @Builder
  skeleton() {
    Column({ space: 8 }) {
      ForEach(['100%', '85%', '50%'], (size: string) => {
        Row() {
          Row().height(16).width('100%').backgroundColor(wikiTheme.border).borderRadius(4)
        }.width(size)
          .opacity(this.pulse)
      }, (size: string) => size)
      Row({ space: 8 }) {
        Row().width(32).height(32).borderRadius(8).backgroundColor(wikiTheme.border)
        Row().width('40%').height(12).backgroundColor(wikiTheme.border).borderRadius(4)
      }.margin({ top: 6 })
      Divider().color(wikiTheme.border)
      Row({ space: 16 }) {
        ForEach([0, 1], (n: number) => {
          Row({ space: 4 }) {
            Row().width(15).height(15).backgroundColor(wikiTheme.border).borderRadius(4)
            Row().width(64).height(12).backgroundColor(wikiTheme.border).borderRadius(4)
          }
        }, (n: number) => n.toString())
      }
    }.width('100%').alignItems(HorizontalAlign.Start).padding(16).backgroundColor(wikiTheme.background)
      .border({ width: 1, color: wikiTheme.border, radius: 16 })
  }

  build() {
    Column() {
      Row() {
        SemanticBadge()
        Blank()
        Image($r('app.media.ic_close_black_24dp')).width(48).height(48).padding(12)
          .supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary)).onClick(this.onCloseClick)
          .accessibilityText($r('app.string.semantic_search_results_close_button_content_description'))
          .accessibilityDescription($r('app.string.semantic_search_results_close_button_content_description'))
      }.width('100%').padding({ right: 4, left: 16, bottom: 8 })
      if (this.viewModel.loadingType === 'Error') {
        WikiErrorView({ errorType: this.viewModel.error ?? 'generic', retryForGenericError: true, retryClickListener: this.onRetry })
          .padding(16)
      } else if (this.viewModel.loadingType === 'Empty') {
        Column({ space: 16 }) {
          Image($r('app.media.illustration_no_results')).objectFit(ImageFit.Contain).fitOriginalSize(true)
          Text($r('app.string.semantic_search_no_results_message')).fontSize(14).fontColor(wikiTheme.primary)
            .textAlign(TextAlign.Center)
        }.padding({ top: 32, bottom: 32, left: 16, right: 16 })
      } else {
        if (this.viewModel.feedbackVisible && !this.submitted) {
          Column() {
            SemanticSearchFeedbackContent({ languageCode: this.viewModel.languageCode, selectedRating: this.chosen,
              onRatingClick: (rating: boolean) => {
                this.getUIContext().animateTo({}, () => { this.chosen = rating })
              }, onSubmitClick: (rating: boolean | undefined, message: string) => {
                this.submitted = true
                this.onFeedbackSubmit(rating, message)
              } })
              .backgroundColor(wikiTheme.border).borderRadius(16)
          }.width('100%').padding({ left: 16, right: 16, bottom: 16 })
        }
        List({ space: 16 }) {
          if (this.viewModel.loadingType === 'Loading') {
            ForEach([1, 2, 3], (n: number) => {
              ListItem() { this.skeleton() }
            }, (n: number) => n.toString())
          } else {
            ForEach(this.viewModel.items, (item: WikiSearchResult) => {
              ListItem() {
                SemanticSearchResultCard({ item: item, languageCode: this.viewModel.languageCode, onItemClick: () => this.onItemClick(item) })
              }
            }, (item: WikiSearchResult) => JSON.stringify(item))
          }
        }.width('100%').layoutWeight(1).padding({ left: 16, right: 16, bottom: 24 })
        .onAppear(() => {
          if (this.viewModel.loadingType === 'Loading') {
            this.getUIContext().animateTo({ duration: 850, iterations: -1, playMode: PlayMode.Alternate }, () => { this.pulse = 0.5 })
          }
        })
      }
    }.width('100%').height('100%').backgroundColor(wikiTheme.paper)
      .direction(this.viewModel.languageCode === 'ar' ? Direction.Rtl : Direction.Ltr)
  }
}