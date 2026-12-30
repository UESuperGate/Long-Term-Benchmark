import { RoutePayload } from '../launch/RoutePayload'
import { common } from '@kit.AbilityKit'
import { systemShare } from '@kit.ShareKit'
import { uniformTypeDescriptor } from '@kit.ArkData'
import { pasteboard } from '@kit.BasicServicesKit'
import { wikiTheme } from '../configuration/WikiTheme'
import { tintFilter } from '../configuration/IconTint'
import { WikiErrorView } from '../configuration/components/WikiErrorView/WikiErrorView'
import { OnThisDayGameLoginPromptCard, WikiGamesStatsCard } from '../configuration/components/WikiGamesModule/WikiGamesModule'
import { OnThisDayGameToolbar } from './components/OnThisDayGamePage/OnThisDayGameToolbar'
import { OnThisDayGameArticleSheet } from './components/OnThisDayGameResultPage/OnThisDayGameArticleSheet'
import { onThisDayGameChrome } from './viewmodel/OnThisDayGamePageViewModel'
import { finishOnThisDayGame } from './OnThisDayGamePage'
import { OnThisDayGameResultPageViewModel } from './viewmodel/OnThisDayGameResultPageViewModel'
import { GameResultArticle } from './model/OnThisDayGameResultPage/GameResultArticle'
import { SaveArticleSheetDialog } from '../collection/components/SaveArticleSheetDialog/SaveArticleSheetDialog'

interface OnThisDayResultArgs {
  date?: number
  wikiSite?: string
  invokeSource?: string
  score?: number
  totalQuestions?: number
  articles?: GameResultArticle[]
  totalGamesPlayed?: number
  currentStreak?: number
  bestStreak?: number
  averageScore?: number
  loggedIn?: boolean
}

@Builder
export function OnThisDayGameResultPageBuilder() {
  OnThisDayGameResultPage()
}

@ComponentV2
export struct OnThisDayGameResultPage {
  @Local private vm: OnThisDayGameResultPageViewModel = new OnThisDayGameResultPageViewModel()
  @Local private showArticleSheet: boolean = false
  @Local private selectedArticle?: GameResultArticle
  // OVERLAY: SaveArticleSheetDialog
  // STATE-UNREAD: Integration binds this flag to the shared SaveArticleSheetDialog.
  @Local private showSaveArticleSheet: boolean = false
  @Local private savedTitles: string[] = []
  private pathStack: NavPathStack = new NavPathStack()
  private args: OnThisDayResultArgs = {}
  private timerId: number = -1

  aboutToAppear(): void {
    this.vm.updateCountdown()
    this.timerId = setInterval(() => this.vm.updateCountdown(), 1000)
  }

  aboutToDisappear(): void {
    if (this.timerId >= 0) clearInterval(this.timerId)
    this.timerId = -1
  }

  private close(): void {
    finishOnThisDayGame(this.pathStack)
  }

  private shareText(content: string, title: string): void {
    const data = new systemShare.SharedData({
      utd: uniformTypeDescriptor.UniformDataType.PLAIN_TEXT, content, title
    })
    new systemShare.ShareController(data).show(this.getUIContext().getHostContext() as common.UIAbilityContext, {})
      .catch(() => {})
  }

  private shareResult(): void {
    const resources = this.getUIContext().getHostContext()!.resourceManager
    const title = resources.getStringSync($r('app.string.on_this_day_game_share_screen_title').id,
      this.vm.score, this.vm.totalQuestions)
    const url = resources.getStringSync($r('app.string.on_this_day_game_share_url').id)
    const linkMessage = resources.getStringSync($r('app.string.on_this_day_game_share_link_message').id, url)
    this.shareText(title + '\n' + linkMessage, title)
  }

  private openArchiveCalendar(): void {
    CalendarPickerDialog.show({ start: this.vm.archiveStartDate(), end: new Date(), selected: new Date(),
      onAccept: (date: Date) => {
        if (date.getTime() < this.vm.archiveStartDate().getTime() || date.getTime() > Date.now()) return
        // TODO(data-layer): prevent dates with a recorded score, as Android's archive calendar does.
        this.args.date = Math.floor(date.getTime() / 1000)
        this.pathStack.replacePathByName('OnThisDayGamePlayPage', this.args)
      }
    })
  }

  private openArticle(article: GameResultArticle): void {
    this.selectedArticle = article
    this.showArticleSheet = true
  }

  private openPage(article: GameResultArticle, newTab: boolean): void {
    this.showArticleSheet = false
    this.pathStack.pushPathByName('PagePage', { title: article.apiTitle,
      displayText: article.displayTitle, wikiSite: this.vm.wikiSite, inNewTab: newTab } as RoutePayload)
  }

  private saveArticle(article: GameResultArticle): void {
    this.selectedArticle = article
    this.showArticleSheet = false
    // OVERLAY: SaveArticleSheetDialog receives the PageTitle for article.apiTitle and wikiSite.
    this.showSaveArticleSheet = true
  }

  private shareArticle(article: GameResultArticle): void {
    this.shareText(article.apiTitle, article.displayTitle)
  }

  private copyArticle(article: GameResultArticle): void {
    const data = pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, article.apiTitle)
    pasteboard.getSystemPasteboard().setData(data)
  }

  @Builder
  private articleMenu(article: GameResultArticle) {
    Menu() {
      MenuItem({ content: $r('app.string.menu_long_press_open_page') })
        .onClick(() => this.openPage(article, false))
      MenuItem({ content: $r('app.string.menu_long_press_open_in_new_tab') })
        .onClick(() => this.openPage(article, true))
      MenuItem({ content: $r('app.string.feed_card_add_to_default_list') })
        .onClick(() => this.saveArticle(article))
      MenuItem({ content: $r('app.string.menu_page_share') })
        .onClick(() => this.shareArticle(article))
      MenuItem({ content: $r('app.string.menu_long_press_copy_page') })
        .onClick(() => this.copyArticle(article))
    }
  }

  @Builder
  private articleCard(article: GameResultArticle) {
    Column() {
      if (article.thumbnailUrl.length > 0) {
        Image(article.thumbnailUrl).objectFit(ImageFit.Cover).width('100%').height(108)
          .onClick(() => this.openArticle(article))
      }
      Text(article.displayTitle).fontSize(16).lineHeight(24).fontColor(wikiTheme.primary)
        .width('100%').onClick(() => this.openArticle(article))
      if (article.description.length > 0) {
        Text(article.description).fontSize(14).fontColor(wikiTheme.secondary).maxLines(3)
          .textOverflow({ overflow: TextOverflow.Ellipsis }).width('100%').margin({ top: 4 })
          .onClick(() => this.openArticle(article))
      }
      Row() {
        Blank()
        Image($r('app.media.ic_more_vert_white_24dp')).supportSvg2(true)
          .colorFilter(tintFilter(wikiTheme.secondary)).width(48).height(48).padding(12)
          .accessibilityDescription($r('app.string.share_via')).bindMenu(this.articleMenu(article))
      }.width('100%')
    }.width('100%').alignItems(HorizontalAlign.Start).backgroundColor(wikiTheme.paper)
      .border({ width: 1, color: wikiTheme.border, radius: 16 }).clip(true)
      .padding({ left: 12, right: 12, top: 12 })
  }

  @Builder
  private articleSheet() {
    if (this.selectedArticle && this.showSaveArticleSheet) {
      SaveArticleSheetDialog({ article: {
        title: this.selectedArticle.displayTitle || this.selectedArticle.apiTitle,
        description: this.selectedArticle.description, thumbUrl: this.selectedArticle.thumbnailUrl,
        isSaved: this.savedTitles.includes(this.selectedArticle.apiTitle)
      }, onToggleSaved: () => {
        if (this.selectedArticle) {
          const title = this.selectedArticle.apiTitle
          this.savedTitles = this.savedTitles.includes(title) ?
            this.savedTitles.filter((item: string) => item !== title) : [...this.savedTitles, title]
        }
        this.showSaveArticleSheet = false
      }, onDismiss: () => { this.showSaveArticleSheet = false } })
    } else if (this.selectedArticle) {
      OnThisDayGameArticleSheet({ article: this.selectedArticle,
      onImageClick: () => {
        this.showArticleSheet = false
        this.pathStack.pushPathByName('FilePagePage', { title: 'File:' + this.selectedArticle!.leadImageName,
          languageCode: this.vm.wikiSite, thumbUrl: this.selectedArticle!.thumbnailUrl } as RoutePayload)
      },
      onSave: () => this.saveArticle(this.selectedArticle!),
      onShare: () => this.shareArticle(this.selectedArticle!),
      onRead: () => this.openPage(this.selectedArticle!, true)
      })
    }
  }

  build() {
    NavDestination() {
      Column() {
        OnThisDayGameToolbar({ showDate: onThisDayGameChrome.showDate,
          dateText: onThisDayGameChrome.dateText, gameEnded: true, onClose: () => this.close() })
        Stack({ alignContent: Alignment.TopStart }) {
          if (this.vm.state === 'loading') {
            Progress({ value: 30, total: 100, type: ProgressType.Linear }).width('100%').height(4)
          } else if (this.vm.state === 'error') {
            WikiErrorView({ caught: this.vm.errorMessage, errorType: 'generic',
              retryForGenericError: true, retryClickListener: () => this.vm.retry(),
              backClickListener: () => this.close() }).align(Alignment.Center)
          } else {
            Scroll() {
              Column() {
                // COLUMN-CENTER: Android resultCardContainer declares gravity="center".
                Column() {
                  Text($r('app.string.on_this_day_game_result', this.vm.score, this.vm.totalQuestions))
                    .fontSize(24).lineHeight(32).fontFamily('serif').fontColor($r('app.color.gray700'))
                  Row({ space: 6 }) {
                    Image($r('app.media.ic_time_24')).supportSvg2(true)
                      .colorFilter(tintFilter($r('app.color.gray700'))).width(24).height(24)
                    Text($r('app.string.on_this_day_game_next_in', this.vm.countdown))
                      .fontSize(16).fontColor($r('app.color.gray700'))
                  }.margin({ top: 16 })
                  Button() {
                    Row({ space: 8 }) {
                      Image($r('app.media.ic_share')).supportSvg2(true)
                        .colorFilter(tintFilter($r('app.color.white'))).width(18).height(18)
                      Text($r('app.string.on_this_day_game_share_button')).fontColor($r('app.color.white'))
                    }
                  }.margin({ top: 16 }).onClick(() => this.shareResult())
                }.width('100%').padding({ left: 16, right: 16, top: 24, bottom: 24 })
                  .backgroundColor(this.vm.cardColor()).borderRadius(12)
                Button() {
                  Row({ space: 8 }) {
                    Image($r('app.media.outline_calendar_clock_24')).supportSvg2(true)
                      .colorFilter(tintFilter(wikiTheme.progressive)).width(24).height(24)
                    Text($r('app.string.on_this_day_game_archive_btn_text'))
                      .fontColor(wikiTheme.progressive)
                  }
                }.width('100%').height(48).backgroundColor(wikiTheme.paper)
                  .border({ width: 1, color: wikiTheme.border, radius: 100 }).margin({ top: 24 })
                  .onClick(() => this.openArchiveCalendar())
                Text($r('app.string.on_this_day_game_your_stats')).fontSize(14)
                  .fontWeight(FontWeight.Medium).fontColor(wikiTheme.primary)
                  .width('100%').margin({ top: 16 })
                if (this.vm.loggedIn) {
                  WikiGamesStatsCard({ showTitle: false,
                    totalGamesPlayed: this.vm.totalGamesPlayed,
                    currentStreak: this.vm.currentStreak, bestStreak: this.vm.bestStreak,
                    averageScore: this.vm.averageScore })
                    .width('100%').margin({ top: 16 })
                } else {
                  OnThisDayGameLoginPromptCard({ onLogInClick: () =>
              this.pathStack.pushPathByName('LoginPage', {
                login_request_source: 'on_this_day_game_result', create_account_first: false } as RoutePayload) })
                    .width('100%').margin({ top: 16 })
                }
                Text($r('app.string.on_this_day_game_result_subtitle')).fontSize(14)
                  .fontWeight(FontWeight.Medium).fontColor(wikiTheme.primary)
                  .width('100%').margin({ top: 24, bottom: 8 })
                Grid() {
                  ForEach(this.vm.articles, (article: GameResultArticle) => {
                    GridItem() { this.articleCard(article) }.padding(8)
                  }, (article: GameResultArticle) => article.apiTitle + article.displayTitle + article.description +
                    article.thumbnailUrl + article.correct.toString())
                }.columnsTemplate('1fr 1fr').width('100%')
              }.width('100%').padding({ left: 16, right: 16, top: 16, bottom: 16 })
                .alignItems(HorizontalAlign.Start)
            }.width('100%').height('100%').align(Alignment.TopStart)
          }
        }.width('100%').layoutWeight(1)
          .bindSheet(this.showArticleSheet || this.showSaveArticleSheet, this.articleSheet(), {
            height: '90%', showClose: false, backgroundColor: wikiTheme.paper,
            onDisappear: () => { this.showArticleSheet = false; this.showSaveArticleSheet = false }
          })
      }.width('100%').height('100%').backgroundColor(wikiTheme.paper)
    }
    .hideTitleBar(true).backgroundColor(wikiTheme.paper)
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
      this.args = (ctx.pathInfo.param as OnThisDayResultArgs | undefined) ?? {}
      this.vm.initialize(this.args.date, this.args.wikiSite)
      this.vm.score = this.args.score ?? 0
      this.vm.totalQuestions = this.args.totalQuestions ?? 5
      this.vm.articles = this.args.articles ?? []
      this.vm.totalGamesPlayed = this.args.totalGamesPlayed ?? 0
      this.vm.currentStreak = this.args.currentStreak ?? 0
      this.vm.bestStreak = this.args.bestStreak ?? 0
      this.vm.averageScore = this.args.averageScore ?? 0
      this.vm.loggedIn = this.args.loggedIn ?? false
      onThisDayGameChrome.showDate = true
      onThisDayGameChrome.dateText = this.vm.dateText
      onThisDayGameChrome.gameEnded = true
    })
  }
}
