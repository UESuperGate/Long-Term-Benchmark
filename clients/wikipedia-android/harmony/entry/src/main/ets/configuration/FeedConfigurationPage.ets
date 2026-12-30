import { RoutePayload } from '../launch/RoutePayload'
import { mainShell } from '../launch/MainShell'
import { tintFilter } from './IconTint'
import { wikiTheme } from './WikiTheme'
import { FeedConfigurationItem, FeedConfigurationType, PersonalizationResult } from './model/FeedConfigurationPage/FeedConfigurationItem'
import { FeedConfigurationPageViewModel } from './viewmodel/FeedConfigurationPageViewModel'

@Builder
export function FeedConfigurationPageBuilder() {
  FeedConfigurationPage()
}

@ComponentV2
export struct FeedConfigurationPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local private vm: FeedConfigurationPageViewModel = new FeedConfigurationPageViewModel()

  private openItem(type: FeedConfigurationType): void {
    switch (type) {
      case 'INTERESTS':
        this.pathStack.pushPathByName('PersonalizationPage', { showInterestsOnly: true } as RoutePayload, (info: PopInfo) => {
          const result = info.result as PersonalizationResult | undefined
          if (result?.interestsUpdated) {
            this.getUIContext().getPromptAction().showToast({
              message: $r('app.string.home_feed_settings_feed_configuration_interests_updated_message')
            })
          }
        })
        break
      case 'LOCATION':
        this.pathStack.pushPathByName('PlacesPage', {} as RoutePayload)
        break
      case 'READING_HISTORY':
        mainShell.select('HistoryFragment')
        this.pathStack.clear()
        break
      case 'LANGUAGES':
        this.pathStack.pushPathByName('WikipediaLanguagesPage', { invokeSource: 'SETTINGS' } as RoutePayload)
        break
    }
  }

  @Builder
  private renderToolbar() {
    Row() {
      Image($r('app.media.ic_arrow_back_black_24dp')).width(48).height(48).padding(12)
        .supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary))
        .accessibilityDescription($r('app.string.search_back_button_content_description'))
        .onClick(() => this.pathStack.pop())
      Text($r('app.string.home_feed_settings_whats_driving_title'))
        .fontSize(24).lineHeight(24).fontWeight(FontWeight.Bold).fontColor(wikiTheme.primary)
        .layoutWeight(1).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
    }.width('100%').height(64).backgroundColor(wikiTheme.paper)
  }

  @Builder
  private content() {
    Scroll() {
      Column() {
        Text($r('app.string.home_feed_settings_feed_configuration_description'))
          .fontSize(14).fontColor(wikiTheme.primary).width('100%')
          .padding({ left: 16, right: 16, top: 8, bottom: 8 })
        Blank().height(16)
        ForEach(this.vm.items(), (item: FeedConfigurationItem) => {
          Row({ space: 4 }) {
            Image(item.icon).width(22).height(22).supportSvg2(true)
              .colorFilter(tintFilter(wikiTheme.primary))
            Column({ space: 4 }) {
              Text(item.title).fontSize(16).fontColor(wikiTheme.primary)
              Text(item.description).fontSize(14).fontColor(wikiTheme.secondary)
            }.layoutWeight(1).alignItems(HorizontalAlign.Start)
          }.width('100%').padding(16).alignItems(VerticalAlign.Top)
            .onClick(() => this.openItem(item.type))
        }, (item: FeedConfigurationItem) => `${item.type}-${item.description.id}`)
      }.width('100%').alignItems(HorizontalAlign.Start)
    }.width('100%').layoutWeight(1).align(Alignment.TopStart)
  }

  build() {
    NavDestination() {
      Column() {
        this.renderToolbar()
        if (this.vm.status === 'loading') {
          Row() {
            LoadingProgress().width(48).height(48).color(wikiTheme.progressive)
          }.width('100%').padding(32).justifyContent(FlexAlign.Center)
        } else {
          this.content()
        }
      }.width('100%').height('100%').backgroundColor(wikiTheme.paper)
    }.hideTitleBar(true).backgroundColor(wikiTheme.paper)
      .onReady((ctx: NavDestinationContext) => {
        this.pathStack = ctx.pathStack
        this.vm.initialize()
      })
      .onBackPressed(() => { this.pathStack.pop(); return true })
  }
}
