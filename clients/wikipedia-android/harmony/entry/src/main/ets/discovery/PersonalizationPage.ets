import { RoutePayload } from '../launch/RoutePayload'
import { wikiTheme } from '../configuration/WikiTheme'
import { tintFilter } from '../configuration/IconTint'
import { PageIndicator } from '../configuration/components/PageIndicator/PageIndicator'
import { SearchBarCard } from '../configuration/components/SearchBarCard/SearchBarCard'
import { ArticleCard } from '../configuration/components/ArticleCard/ArticleCard'
import { WikiCard } from '../configuration/components/WikiCard/WikiCard'
import { WikiErrorView } from '../configuration/components/WikiErrorView/WikiErrorView'
import { HtmlText } from '../configuration/components/HtmlText/HtmlText'
import { PersonalizationArgs, PersonalizationSearchResult, PersonalizationArticle, PersonalizationTopic,
  PersonalizationPreview, HomePreferenceType } from './model/PersonalizationPage/PersonalizationModels'
import { PersonalizationPageViewModel } from './viewmodel/PersonalizationPageViewModel'

@Builder
export function PersonalizationPageBuilder() {
  PersonalizationPage()
}

@ComponentV2
export struct PersonalizationPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: PersonalizationPageViewModel = new PersonalizationPageViewModel()

  private finish(): void {
    if (this.vm.showInterestsOnly) {
      this.pathStack.pop({ interestsUpdated: this.vm.interestsUpdated })
    } else {
      this.pathStack.pop()
    }
  }

  private complete(): void {
    if (this.vm.showInterestsOnly) {
      this.finish()
      return
    }
    // Android returns RESULT_OK to the caller and starts ExploreFeedBuildingActivity before finishing.
    this.pathStack.pop(true)
    this.pathStack.pushPathByName('ExploreFeedBuildingPage', {} as RoutePayload)
  }

  private next(): void {
    if (this.vm.advance()) this.complete()
  }

  private search(): void {
    this.pathStack.pushPathByName('SearchPage',
      { invokeSource: 'FEED_INTEREST_SELECTION', returnLink: true } as RoutePayload, (info: PopInfo) => {
        const result: PersonalizationSearchResult = info.result as PersonalizationSearchResult
        if (result?.extraReturnLinkTitle) this.vm.addFromSearch(result.extraReturnLinkTitle)
      })
  }

  @Builder
  private curiosity() {
    Column() {
      Row().layoutWeight(1)
      Image($r('app.media.yir_puzzle_browser')).width(125).height(125)
      Row().height(24)
      Text($r('app.string.explore_feed_onboarding_curiosity_title'))
        .fontSize(28).fontWeight(FontWeight.Medium).fontColor(wikiTheme.primary)
        .width('100%').padding({ left: 24, right: 24, top: 16, bottom: 16 })
      Text($r('app.string.explore_feed_onboarding_curiosity_description'))
        .fontSize(16).fontColor(wikiTheme.primary).width('100%').padding({ left: 24, right: 24 })
      Row().layoutWeight(1)
    }.width('100%').height('100%').alignItems(HorizontalAlign.Center).backgroundColor(wikiTheme.paper)
  }

  @Builder
  private topicChips() {
    Scroll() {
      Row({ space: 8 }) {
        ForEach(this.vm.topics, (topic: PersonalizationTopic) => {
          Row({ space: 4 }) {
            Image(topic.selected ? $r('app.media.ic_check_black_24dp') : $r('app.media.ic_add_gray_white_24dp'))
              .width(16).height(16).supportSvg2(true).colorFilter(tintFilter(topic.selected ?
                wikiTheme.progressive : wikiTheme.primary))
            Text(topic.title).fontSize(14).fontColor(topic.selected ? wikiTheme.progressive : wikiTheme.primary)
          }.padding({ left: 12, right: 12, top: 8, bottom: 8 })
            .backgroundColor(topic.selected ? $r('app.color.blue300_15') : wikiTheme.background)
            .border({ width: topic.selected ? 0 : 1, color: wikiTheme.border, radius: 8 })
            .borderRadius(8).onClick(() => this.vm.toggleTopic(topic.id))
        }, (topic: PersonalizationTopic) => `${topic.id}-${topic.selected}`)
      }.padding({ left: 16, right: 16 }).justifyContent(FlexAlign.Start)
    }.width('100%').height(48).scrollable(ScrollDirection.Horizontal).scrollBar(BarState.Off)
      .align(Alignment.Start)
  }

  @Builder
  private interestArticles() {
    if (this.vm.articleStatus === 'error') {
      Column() {
        WikiErrorView({ caught: this.vm.errorMessage, retryForGenericError: true,
          retryClickListener: () => this.vm.retryArticles() }).width('100%')
      }.width('100%').layoutWeight(1)
    } else if (this.vm.articleStatus === 'loading') {
      Grid() {
        ForEach([0, 1, 2, 3, 4, 5, 6, 7, 8, 9], (index: number) => {
          GridItem() {
            Row().width('100%').height(200).borderRadius(16).backgroundColor(wikiTheme.background)
          }
        }, (index: number) => index.toString())
      }.width('100%').layoutWeight(1).columnsTemplate('1fr 1fr').columnsGap(16).rowsGap(16)
        .padding({ left: 16, right: 16 })
    } else {
      Grid() {
        ForEach(this.vm.articles, (article: PersonalizationArticle) => {
          GridItem() {
            ArticleCard({ item: article.page, isSelected: article.selected,
              onItemClick: () => this.vm.toggleArticle(article.id) }).width('100%')
          }
        }, (article: PersonalizationArticle) => `${article.id}-${article.selected}`)
      }.width('100%').layoutWeight(1).columnsTemplate('1fr 1fr').columnsGap(16).rowsGap(16)
        .padding({ left: 16, right: 16, bottom: 16 })
    }
  }

  @Builder
  private selectionFooter() {
    Column() {
      Divider().color(wikiTheme.border)
      Row() {
        if (this.vm.selectedCount() > 0) {
          Text($r('app.string.multi_select_items_selected', this.vm.selectedCount()))
            .fontSize(14).fontWeight(FontWeight.Bold).fontColor(wikiTheme.primary).layoutWeight(1)
          Button($r('app.string.explore_feed_deselect_all_button_label'))
            .fontSize(14).fontColor(wikiTheme.secondary).backgroundColor(wikiTheme.background)
            .borderRadius(8).onClick(() => this.vm.deselectAll())
        } else {
          Text($r('app.string.recommended_reading_list_interest_select_minimum'))
            .fontSize(14).fontColor(wikiTheme.primary)
        }
      }.width('100%').padding({ left: 16, right: 16, top: 14, bottom: 14 })
        .justifyContent(FlexAlign.SpaceBetween).alignItems(VerticalAlign.Center)
    }.width('100%').backgroundColor(wikiTheme.paper)
  }

  @Builder
  private interests() {
    Column() {
      Row() {
        if (this.vm.showInterestsOnly) {
          Image($r('app.media.ic_arrow_back_black_24dp')).width(24).height(24)
            .supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary))
            .onClick(() => this.finish()).margin({ right: 12 })
        }
        Text($r('app.string.recommended_reading_list_interest_pick_title'))
          .fontSize(22).fontWeight(FontWeight.Medium).fontColor(wikiTheme.primary)
      }.width('100%').padding({ left: 16, right: 16 }).justifyContent(FlexAlign.Start)
        .alignItems(VerticalAlign.Center)
      Row().height(16)
      SearchBarCard({ text: $r('app.string.recommended_reading_list_interest_pick_search_hint'),
        onSearchClick: () => this.search() }).width('100%').padding({ left: 16, right: 16 })
      Row().height(16)
      this.topicChips()
      Row().height(16)
      this.interestArticles()
      this.selectionFooter()
    }.width('100%').height('100%').padding({ top: 40 }).alignItems(HorizontalAlign.Start)
      .backgroundColor(wikiTheme.paper)
  }

  @Builder
  private preferenceSection(type: HomePreferenceType) {
    Column({ space: 8 }) {
      Row() {
        Radio({ value: type, group: 'homePreference' })
          .checked(this.vm.selectedType === type)
          .enabled(type === 'COMMUNITY' || this.vm.personalizedStatus !== 'empty')
          .radioStyle({ checkedBackgroundColor: wikiTheme.primary })
          .onChange(() => this.vm.selectPreference(type))
        Text(type === 'COMMUNITY' ?
          $r('app.string.explore_feed_preference_community_content_title') :
          $r('app.string.explore_feed_preference_personalized_content_title'))
          .fontSize(16).fontWeight(type === 'PERSONALIZED' && this.vm.personalizedStatus === 'empty' ?
            FontWeight.Normal : FontWeight.Medium)
          .fontColor(type === 'PERSONALIZED' && this.vm.personalizedStatus === 'empty' ?
            wikiTheme.inactive : wikiTheme.primary)
      }.width('100%').padding({ left: 8, right: 8 }).justifyContent(FlexAlign.Start)
        .alignItems(VerticalAlign.Center).onClick(() => this.vm.selectPreference(type))
      if (type === 'PERSONALIZED' && this.vm.personalizedStatus === 'empty') {
        Text($r('app.string.explore_feed_personalized_preference_empty_state_text'))
          .fontSize(16).fontColor(wikiTheme.primary).padding({ left: 24, right: 24 })
      } else if ((type === 'COMMUNITY' && this.vm.communityStatus === 'error') ||
        (type === 'PERSONALIZED' && this.vm.personalizedStatus === 'error')) {
        WikiErrorView({ caught: this.vm.errorMessage,
          retryClickListener: () => this.vm.retryPreview(type) }).width('100%')
      } else if ((type === 'COMMUNITY' && this.vm.communityStatus === 'loading') ||
        (type === 'PERSONALIZED' && this.vm.personalizedStatus === 'loading')) {
        Scroll() {
          Row({ space: 16 }) {
            ForEach([0, 1, 2], (index: number) => {
              Row().width(185).height(230).borderRadius(12).backgroundColor(wikiTheme.background)
            }, (index: number) => index.toString())
          }.padding({ left: 24, right: 24 })
        }.width('100%').height(230).scrollable(ScrollDirection.Horizontal).align(Alignment.Start)
      } else {
        Scroll() {
          Row({ space: 16 }) {
            ForEach(type === 'COMMUNITY' ? this.vm.communityPreview : this.vm.personalizedPreview,
              (content: PersonalizationPreview) => {
                WikiCard({ hasBorder: true, elevation: 0, shape: 12, cardWidth: 185 }) {
                  Column() {
                    Stack({ alignContent: Alignment.BottomStart }) {
                      if (content.imageUrl) {
                        Image(content.imageUrl).width(185).height(108).objectFit(ImageFit.Cover)
                      } else {
                        Row().width(185).height(108).backgroundColor(wikiTheme.border)
                      }
                      if (content.tag) {
                        Text(content.tag).fontSize(12).fontWeight(FontWeight.Medium)
                          .fontColor(wikiTheme.paper).padding({ left: 12, right: 12, top: 4, bottom: 4 })
                          .borderRadius(8).backgroundColor(wikiTheme.progressive).margin(8)
                      }
                    }.width(185).height(108)
                    Column({ space: 4 }) {
                      HtmlText({ text: content.title, style: { size: 14, weight: FontWeight.Medium }, maxLines: 2, contentWidth: 153 })
                      HtmlText({ text: content.description, style: { size: 14 }, maxLines: 3, contentWidth: 153,
                        color: wikiTheme.secondary })
                    }.width(185).padding(16).alignItems(HorizontalAlign.Start)
                  }.width(185).height(230).alignItems(HorizontalAlign.Start)
                }
              }, (content: PersonalizationPreview) => `${content.id}-${content.title}-${content.description}`)
          }.padding({ left: 24, right: 24 })
        }.width('100%').height(230).scrollable(ScrollDirection.Horizontal).align(Alignment.Start)
      }
    }.width('100%').alignItems(HorizontalAlign.Start)
  }

  @Builder
  private homePreference() {
    Column({ space: 8 }) {
      Text($r('app.string.explore_feed_preference_selection_screen_title'))
        .fontSize(22).fontWeight(FontWeight.Medium).fontColor(wikiTheme.primary)
        .padding({ left: 16, right: 16 })
      Scroll() {
        Column({ space: 24 }) {
          this.preferenceSection('COMMUNITY')
          this.preferenceSection('PERSONALIZED')
        }.width('100%').alignItems(HorizontalAlign.Start)
      }.width('100%').layoutWeight(1).align(Alignment.TopStart)
    }.width('100%').height('100%').padding({ top: 40 }).alignItems(HorizontalAlign.Start)
      .backgroundColor(wikiTheme.paper)
  }

  @Builder
  private bottomBar() {
    Column() {
      Divider().color(wikiTheme.border)
      Row() {
        if (!this.vm.showInterestsOnly) {
          Text($r('app.string.onboarding_skip')).fontSize(14).fontColor(wikiTheme.placeholder)
            .onClick(() => this.finish())
          Row() {
            PageIndicator({ pageCount: 3, currentPage: this.vm.pageIndex })
          }.layoutWeight(1).justifyContent(FlexAlign.Center).alignItems(VerticalAlign.Center)
        } else {
          Row().layoutWeight(1)
        }
        Image($r('app.media.ic_arrow_forward_black_24dp')).width(48).height(48).padding(12)
          .supportSvg2(true).colorFilter(tintFilter(wikiTheme.progressive))
          .accessibilityDescription($r('app.string.onboarding_next')).onClick(() => this.next())
      }.width('100%').height(56).alignItems(VerticalAlign.Center)
        .justifyContent(FlexAlign.SpaceBetween).padding({ left: 16, right: 16 })
    }.width('100%').backgroundColor(wikiTheme.paper)
  }

  build() {
    NavDestination() {
      Column() {
        if (this.vm.currentStep() === 'CURIOSITY') {
          Column() { this.curiosity() }.width('100%').layoutWeight(1)
        } else if (this.vm.currentStep() === 'INTERESTS') {
          Column() { this.interests() }.width('100%').layoutWeight(1)
        } else {
          Column() { this.homePreference() }.width('100%').layoutWeight(1)
        }
        this.bottomBar()
      }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
        .backgroundColor(wikiTheme.paper)
    }.hideTitleBar(true).backgroundColor(wikiTheme.paper)
      .onReady((ctx: NavDestinationContext) => {
        this.pathStack = ctx.pathStack
        const args: PersonalizationArgs = (ctx.pathInfo.param as PersonalizationArgs) ?? {}
        this.vm.init(args.showInterestsOnly ?? false)
      })
      .onBackPressed(() => { this.finish(); return true })
  }
}
