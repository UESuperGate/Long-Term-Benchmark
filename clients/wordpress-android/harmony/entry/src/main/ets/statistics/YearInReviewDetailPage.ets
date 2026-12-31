import { MainTopAppBar } from '../pages/components/DebugSharedPreferenceFlagsPage/MainTopAppBar';
import { YearCardModel, YearInReviewDetailPageViewModel, YearInReviewParams } from './viewmodel/YearInReviewDetailPageViewModel';

@Builder
export function YearInReviewDetailPageBuilder() {
  YearInReviewDetailPage();
}

@ComponentV2
export struct YearInReviewDetailPage {
  @Local private vm: YearInReviewDetailPageViewModel = new YearInReviewDetailPageViewModel();
  private pathStack: NavPathStack = new NavPathStack();

  @Builder
  private metricRow(label: Resource, value: string) {
    Row() {
      Text(label).layoutWeight(1)
      Text(value).fontWeight(FontWeight.Bold)
    }.width('100%').padding({ top: 8, bottom: 8 })
  }

  build() {
    NavDestination() {
      Column() {
        MainTopAppBar({ title: $r('app.string.stats_insights_year_in_review_title'), onNavigationIconClick: () => this.pathStack.pop() })
        if (this.vm.state === 'loading') {
          Column({ space: 16 }) {
            ForEach([0, 1, 2], () => {
              Column({ space: 8 }) {
                Row().width('60%').height(20).backgroundColor($r('app.color.colorPrimary')).opacity(0.12)
                ForEach([0, 1, 2, 3], () => {
                  Row().width('100%').height(16).backgroundColor($r('app.color.colorPrimary')).opacity(0.1)
                })
              }.width('100%').padding(16).borderRadius(10).backgroundColor($r('app.color.colorSurface'))
            })
          }.width('100%').padding(16)
        } else if (this.vm.state === 'error') {
          Column({ space: 16 }) {
            Text(this.vm.errorMessage.length > 0 ? this.vm.errorMessage : $r('app.string.stats_error_api')).textAlign(TextAlign.Center)
            Button($r('app.string.retry')).onClick(() => void this.vm.retry())
          }.width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
        } else {
          Scroll() {
            Column({ space: 16 }) {
              // FOREACH-KEY: year string keys stats year-in-review cards
              ForEach(this.vm.cards, (card: YearCardModel) => {
                Column() {
                  Text(card.title).fontSize(18).fontWeight(FontWeight.Bold).padding({ bottom: 8 })
                  this.metricRow($r('app.string.posts'), card.posts)
                  Divider()
                  this.metricRow($r('app.string.stats_comments'), card.comments)
                  this.metricRow($r('app.string.stats_insights_average_comments'), card.avgComments)
                  Divider()
                  this.metricRow($r('app.string.stats_likes'), card.likes)
                  this.metricRow($r('app.string.stats_insights_average_likes'), card.avgLikes)
                  Divider()
                  this.metricRow($r('app.string.stats_insights_total_words'), card.words)
                  this.metricRow($r('app.string.stats_insights_average_words'), card.avgWords)
                }.width('100%').padding(16).borderRadius(10).backgroundColor($r('app.color.colorSurface'))
              }, (card: YearCardModel) => card.year)
            }.width('100%').padding(16)
          }.layoutWeight(1)
        }
      }.width('100%').height('100%')
    }.hideTitleBar(true).onReady((context: NavDestinationContext) => {
      this.pathStack = context.pathStack;
      this.vm.initialize(context.pathInfo.param as YearInReviewParams | undefined);
    })
  }
}