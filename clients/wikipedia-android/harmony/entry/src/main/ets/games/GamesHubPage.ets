import { common } from '@kit.AbilityKit'
import { RoutePayload } from '../launch/RoutePayload'
import { wikiTheme } from '../configuration/WikiTheme'
import { tintFilter } from '../configuration/IconTint'
import { WikiCard } from '../configuration/components/WikiCard/WikiCard'
import { WikiErrorView } from '../configuration/components/WikiErrorView/WikiErrorView'
import { NotificationButtonView } from '../configuration/components/NotificationButtonView/NotificationButtonView'
import { mainShell } from '../launch/MainShell'
import { GamesHubPageViewModel } from './viewmodel/GamesHubPageViewModel'
import { GamesHubCard, GamesHubLanguage } from './model/GamesHubPage/GamesHubModels'

@Builder
export function GamesHubPageBuilder() {
  GamesHubPage()
}

@ComponentV2
export struct GamesHubPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: GamesHubPageViewModel = new GamesHubPageViewModel()
  @Local showOverflow: boolean = false
  @Local showArchivePicker: boolean = false
  @Local archiveMonth: Date = new Date()
  @Local archiveSelection: Date = new Date()
  @Local archiveScores: Record<string, number> = {}
  @Local showUnavailableMessage: boolean = false
  @Local userDragging: boolean = false
  @Local secondsUntilNextDay: number = 0
  private countdownTimer: number = 0

  aboutToAppear(): void {
    this.vm.load()
    this.updateCountdown()
    this.countdownTimer = setInterval(() => this.updateCountdown(), 1000)
  }

  aboutToDisappear(): void {
    if (this.countdownTimer) {
      clearInterval(this.countdownTimer)
      this.countdownTimer = 0
    }
  }

  private updateCountdown(): void {
    const now = new Date()
    const nextDay = new Date(now.getFullYear(), now.getMonth(), now.getDate() + 1)
    const remaining = Math.max(0, Math.floor((nextDay.getTime() - now.getTime()) / 1000))
    if (this.secondsUntilNextDay < 3600 && remaining > 23 * 3600) {
      this.vm.load()
    }
    this.secondsUntilNextDay = remaining
  }

  private countdownText(): string {
    const hours = Math.floor(this.secondsUntilNextDay / 3600).toString().padStart(2, '0')
    const minutes = Math.floor((this.secondsUntilNextDay % 3600) / 60).toString().padStart(2, '0')
    const seconds = (this.secondsUntilNextDay % 60).toString().padStart(2, '0')
    return `${hours}:${minutes}:${seconds}`
  }

  private openGame(card: GamesHubCard, review: boolean = false): void {
    this.pathStack.pushPathByName('OnThisDayGamePage', {
      invokeSource: 'GAMES_HUB', wikiSite: this.vm.selectedLanguage,
      date: this.vm.dateKey(card.date),
      gameStatus: review ? 'GAME_COMPLETED' : card.state === 'progress' ? 'GAME_IN_PROGRESS' : ''
    } as RoutePayload, () => this.vm.load())
  }

  private showArchive(): void {
    this.archiveMonth = new Date()
    this.archiveSelection = new Date()
    // TODO(data-layer) Fill archiveScores from DailyGameHistoryDao for the selected language.
    this.showArchivePicker = true
  }

  private monthCells(): number[] {
    const year = this.archiveMonth.getFullYear()
    const month = this.archiveMonth.getMonth()
    const offset = new Date(year, month, 1).getDay()
    const count = new Date(year, month + 1, 0).getDate()
    return Array.from({ length: offset + count }, (_: number, index: number) => index - offset + 1)
  }

  private changeMonth(offset: number): void {
    this.archiveMonth = new Date(this.archiveMonth.getFullYear(), this.archiveMonth.getMonth() + offset, 1)
  }

  private firstArchiveDate(): Date {
    // OnThisDayGameViewModel.dateReleasedForLang, lines 384–386.
    return this.vm.selectedLanguage === 'de' ? new Date(2025, 1, 20) : new Date(2025, 4, 21)
  }

  private scoreForDay(day: number): number {
    const selected = new Date(this.archiveMonth.getFullYear(), this.archiveMonth.getMonth(), day)
    const score = this.archiveScores[this.vm.dateKey(selected)]
    return score === undefined ? -1 : score
  }

  private archiveDayColor(day: number): ResourceColor {
    const score = this.scoreForDay(day)
    if (score >= 0 && score <= 2) { return $r('app.color.yellow200') }
    if (score <= 4 && score >= 3) { return $r('app.color.orange200') }
    if (score === 5) { return $r('app.color.green600') }
    const selected = new Date(this.archiveMonth.getFullYear(), this.archiveMonth.getMonth(), day)
    return selected.getTime() === this.archiveSelection.getTime() ? wikiTheme.background : wikiTheme.paper
  }

  private chooseArchiveDate(day: number): void {
    const selected = new Date(this.archiveMonth.getFullYear(), this.archiveMonth.getMonth(), day)
    if (selected.getTime() > Date.now() || selected.getTime() < this.firstArchiveDate().getTime()) {
      return
    }
    const score = this.scoreForDay(day)
    if (score >= 0) {
      this.getUIContext().getPromptAction().showToast({
        message: $r('app.string.on_this_day_game_score_toast_message', score, 5)
      })
      return
    }
    this.archiveSelection = selected
  }

  private confirmArchiveDate(): void {
    this.showArchivePicker = false
    this.openGame(new GamesHubCard(this.archiveSelection))
  }

  private openStats(): void {
    mainShell.select('ActivityTabFragment')
    this.pathStack.pop()
    // Host integration must scroll the Activity tab to its games module and show the language snackbar when required.
  }

  private openLearnMore(languageHelp: boolean = false): void {
    const context = this.getUIContext().getHostContext()
    if (context) {
      const key = languageHelp ? $r('app.string.on_this_day_game_wiki_languages_url') : $r('app.string.games_hub_wiki_url')
      context.resourceManager.getStringValue(key.id).then((url: string) => (context as common.UIAbilityContext).openLink(url).catch(() => {}))
    }
  }

  private selectLanguage(language: GamesHubLanguage): void {
    if (!this.vm.selectLanguage(language)) {
      this.showUnavailableMessage = true
    } else {
      this.showUnavailableMessage = false
    }
  }

  @Builder
  private languageChip(language: GamesHubLanguage) {
    Row({ space: 4 }) {
      if (this.vm.selectedLanguage === language.code) {
        Image($r('app.media.ic_check_black_24dp')).width(18).height(18).supportSvg2(true)
          .colorFilter(tintFilter(wikiTheme.primary))
      }
      Text(language.name).fontSize(14).fontWeight(FontWeight.Medium)
        .fontColor(language.supported ? wikiTheme.primary : wikiTheme.inactive)
    }.height(32).padding({ left: 10, right: 10 })
      .border({ width: 1, color: wikiTheme.border, radius: 16 })
      .backgroundColor(this.vm.selectedLanguage === language.code ? wikiTheme.background : wikiTheme.paper)
      .onClick(() => this.selectLanguage(language))
  }

  @Builder
  private cardEvent(text: string, imageUrl: string) {
    Row({ space: 16 }) {
      Text(text || $r('app.string.on_this_day_game_splash_message'))
        .fontSize(14).lineHeight(24).fontColor(wikiTheme.secondary).maxLines(3)
        .textOverflow({ overflow: TextOverflow.Ellipsis }).layoutWeight(1)
      if (imageUrl) {
        Image(imageUrl).width(72).height(72).borderRadius(8).objectFit(ImageFit.Cover)
      }
    }.padding(16).width('100%').layoutWeight(1)
  }

  @Builder
  private cardContents(card: GamesHubCard, index: number) {
    Column() {
      if (card.state === 'preview' && index === 0) {
        Row({ space: 12 }) {
          Image($r('app.media.ic_events_24dp')).width(24).height(24).supportSvg2(true)
            .colorFilter(tintFilter(wikiTheme.primary))
          Text(this.vm.dateLabel(card.date)).fontSize(16).fontWeight(FontWeight.Medium).fontColor(wikiTheme.primary)
        }.padding({ left: 16, right: 16, top: 16, bottom: 8 }).width('100%')
        this.cardEvent(card.eventOne, card.imageOne)
        Divider().color(wikiTheme.border)
        this.cardEvent(card.eventTwo, card.imageTwo)
        Row() {
          Blank()
          Button($r('app.string.on_this_day_game_play_today_btn_text'))
            .backgroundColor(wikiTheme.background).fontColor(wikiTheme.progressive)
            .onClick(() => this.openGame(card))
        }.width('100%').padding({ left: 16, right: 16, top: 8, bottom: 16 })
      } else {
        Image(card.state === 'completed' ? $r('app.media.ic_event_available') : $r('app.media.ic_events_24dp'))
          .width(44).height(44).supportSvg2(true)
          .colorFilter(tintFilter(card.state === 'completed' ? $r('app.color.green700') : wikiTheme.progressive))
        Text(this.vm.dateLabel(card.date)).fontSize(16).fontWeight(FontWeight.Medium)
          .fontColor(wikiTheme.primary).margin({ top: 16 })
        if (card.state === 'progress') {
          Text(index === 0 ? $r('app.string.on_this_day_game_card_progress_label', card.question + 1) :
            $r('app.string.on_this_day_game_card_progress_short_label', card.question + 1))
            .fontSize(14).lineHeight(24).fontColor(wikiTheme.secondary)
        } else if (card.state === 'completed') {
          Text(index === 0 ? $r('app.string.on_this_day_game_explore_feed_card_score_message',
            card.score, card.total, this.countdownText()) :
            $r('app.string.on_this_day_game_explore_feed_card_score_short_message', card.score, card.total))
            .fontSize(14).lineHeight(24).fontColor(wikiTheme.secondary)
        }
        Blank()
        if (index === 0 && card.state === 'progress') {
          Button($r('app.string.on_this_day_game_continue_btn_text'))
            .backgroundColor(wikiTheme.background).fontColor(wikiTheme.progressive)
            .alignSelf(ItemAlign.End).onClick(() => this.openGame(card))
        } else if (index === 0 && card.state === 'completed') {
          Row({ space: 12 }) {
            Button($r('app.string.on_this_day_game_review_results_btn_text'))
              .backgroundColor(wikiTheme.background).fontColor(wikiTheme.progressive)
              .onClick(() => this.openGame(card, true))
            Button($r('app.string.on_this_day_game_archive_btn_text'), { type: ButtonType.Normal })
              .backgroundColor(Color.Transparent).fontColor(wikiTheme.progressive)
              .onClick(() => this.showArchive())
          }.width('100%')
        }
      }
    }.width('100%').height('100%').padding(index === 0 && card.state === 'preview' ? 0 : 16)
      .hitTestBehavior(HitTestMode.Transparent)
      .alignItems(HorizontalAlign.Start)
  }

  @Builder
  private gameCard(card: GamesHubCard, index: number) {
    WikiCard({ hasBorder: true, elevation: 2, content: () => {
      this.cardContents(card, index)
    } }).width(index === 0 ? 320 : 170).height(350)
      .onClick(() => {
        if (index > 0 || card.state === 'completed') {
          this.openGame(card)
        }
      })
      .margin({ top: 8, bottom: 8 })
  }

  @Builder
  private archiveContents() {
    Column() {
      Image($r('app.media.event_repeat_24dp')).width(44).height(44).supportSvg2(true)
        .colorFilter(tintFilter(wikiTheme.primary))
      Text($r('app.string.on_this_day_game_card_archive_label'))
        .fontSize(16).fontWeight(FontWeight.Medium).fontColor(wikiTheme.primary).margin({ top: 16 })
    }.width('100%').height('100%').padding(16).alignItems(HorizontalAlign.Start)
      .hitTestBehavior(HitTestMode.Transparent)
  }

  @Builder
  private archiveCard() {
    WikiCard({ hasBorder: true, elevation: 2, content: () => { this.archiveContents() } })
      .width(170).height(350).margin({ top: 8, bottom: 8 }).onClick(() => this.showArchive())
  }

  @Builder
  private archiveSheet() {
    Column() {
      Text($r('app.string.on_this_day_game_archive_calendar_title'))
        .fontSize(20).fontWeight(FontWeight.Medium).fontColor(wikiTheme.primary)
        .width('100%').margin({ bottom: 20 })
      Row() {
        Text('‹').fontSize(24).fontColor(wikiTheme.progressive).onClick(() => this.changeMonth(-1))
        Blank()
        Text(this.archiveMonth.toLocaleDateString(undefined, { month: 'long', year: 'numeric' }))
          .fontSize(18).fontColor(wikiTheme.primary)
        Blank()
        Text('›').fontSize(24).fontColor(wikiTheme.progressive).onClick(() => this.changeMonth(1))
      }.width('100%').margin({ bottom: 12 })
      Row() {
        ForEach([0, 1, 2, 3, 4, 5, 6], (weekday: number) => {
          Text(new Date(2025, 5, 1 + weekday).toLocaleDateString(undefined, { weekday: 'short' }))
            .fontSize(12).fontColor(wikiTheme.secondary).textAlign(TextAlign.Center).layoutWeight(1)
        }, (weekday: number) => weekday.toString())
      }.width('100%')
      Grid() {
        ForEach(this.monthCells(), (day: number) => {
          GridItem() {
            Text(day > 0 ? day.toString() : '').fontSize(16).fontColor(wikiTheme.primary)
              .width(40).height(40).textAlign(TextAlign.Center)
              .backgroundColor(day > 0 ? this.archiveDayColor(day) : wikiTheme.paper)
              .borderRadius(20)
              .onClick(() => { if (day > 0) { this.chooseArchiveDate(day) } })
          }
        }, (day: number, index: number) => `${this.archiveMonth.getTime()}-${index}-${day}`)
      }.columnsTemplate('1fr 1fr 1fr 1fr 1fr 1fr 1fr').width('100%').height(270)
      Row({ space: 16 }) {
        Blank()
        Button($r('app.string.games_hub_calendar_cancel'), { type: ButtonType.Normal })
          .backgroundColor(Color.Transparent).fontColor(wikiTheme.progressive)
          .onClick(() => { this.showArchivePicker = false })
        Button($r('app.string.games_hub_calendar_ok'), { type: ButtonType.Normal })
          .backgroundColor(Color.Transparent).fontColor(wikiTheme.progressive)
          .onClick(() => this.confirmArchiveDate())
      }.width('100%')
    }.width('100%').padding(24).backgroundColor(wikiTheme.paper).alignItems(HorizontalAlign.Start)
  }

  build() {
    NavDestination() {
      Column() {
        Row() {
          Image($r('app.media.ic_arrow_back_black_24dp')).width(24).height(24).supportSvg2(true)
            .colorFilter(tintFilter(wikiTheme.primary)).margin({ left: 16, right: 16 })
            .onClick(() => this.pathStack.pop())
          Text($r('app.string.games_hub_activity_title')).fontSize(20).fontWeight(FontWeight.Medium)
            .fontColor(wikiTheme.primary).layoutWeight(1)
          if (mainShell.accountName) {
            NotificationButtonView({ unreadCount: mainShell.unreadCount,
              action: () => this.pathStack.pushPathByName('NotificationPage', null) })
          }
          Image($r('app.media.ic_more_vert_white_24dp')).width(24).height(24).supportSvg2(true)
            .colorFilter(tintFilter(wikiTheme.primary)).margin({ left: 12, right: 16 })
            .onClick(() => { this.showOverflow = !this.showOverflow })
        }.width('100%').height(56)
        if (this.showOverflow) {
          Column() {
            Row({ space: 12 }) {
              Image($r('app.media.ic_leaderboard_24')).width(24).height(24).supportSvg2(true)
              Text($r('app.string.games_hub_activity_overflow_view_game_stats')).fontColor(wikiTheme.primary)
            }.padding(12).onClick(() => { this.showOverflow = false; this.openStats() })
            Row({ space: 12 }) {
              Image($r('app.media.ic_info_outline_black_24dp')).width(24).height(24).supportSvg2(true)
              Text($r('app.string.games_hub_activity_overflow_learn_more')).fontColor(wikiTheme.primary)
            }.padding(12).onClick(() => { this.showOverflow = false; this.openLearnMore() })
          }.backgroundColor(wikiTheme.paper).border({ width: 1, color: wikiTheme.border })
            .alignItems(HorizontalAlign.Start)
        }
        Refresh({ refreshing: this.vm.refreshing }) {
          Column() {
            Scroll() {
              Row({ space: 8 }) {
                ForEach(this.vm.languages, (language: GamesHubLanguage) => {
                  this.languageChip(language)
                }, (language: GamesHubLanguage) => language.code + String(language.supported) + this.vm.selectedLanguage)
              }.padding({ left: 16, right: 16 }).height(48)
            }.scrollable(ScrollDirection.Horizontal).width('100%').align(Alignment.Start)
            if (this.vm.state === 'loading') {
              Column({ space: 16 }) {
                Row().height(48).width('100%').borderRadius(4).backgroundColor(wikiTheme.background)
                Row().height(350).width('100%').borderRadius(4).backgroundColor(wikiTheme.background)
              }.padding({ left: 16, right: 16, top: 8 }).width('100%')
            } else if (this.vm.state === 'error') {
              WikiErrorView({ errorType: 'generic', retryForGenericError: true,
                retryClickListener: () => this.vm.load() })
            } else {
              Text($r('app.string.on_this_day_game_title')).fontSize(24).fontWeight(FontWeight.Medium)
                .fontColor(wikiTheme.primary).margin({ left: 16, top: 16, bottom: 8 })
              Scroll() {
                Row({ space: 16 }) {
                  ForEach(this.vm.cards, (card: GamesHubCard, index: number) => {
                    this.gameCard(card, index)
                  }, (card: GamesHubCard) => this.vm.dateKey(card.date) + card.state + String(card.question) + String(card.score))
                  this.archiveCard()
                }.padding({ left: 16, right: 16 })
              }.scrollable(ScrollDirection.Horizontal).width('100%').align(Alignment.Start)
            }
          }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
        }.onStateChange((status: RefreshStatus) => {
          if (status === RefreshStatus.Drag || status === RefreshStatus.OverDrag) {
            this.userDragging = true
          } else if (status === RefreshStatus.Inactive || status === RefreshStatus.Done) {
            this.userDragging = false
          }
        }).onRefreshing(() => {
          if (this.userDragging) {
            this.userDragging = false
            this.vm.load(true)
          }
        }).width('100%').layoutWeight(1)
        if (this.showUnavailableMessage) {
          Row({ space: 12 }) {
            Text($r('app.string.games_hub_activity_games_unavailable_message'))
              .fontSize(14).fontColor(wikiTheme.paper).layoutWeight(1)
            Text($r('app.string.games_hub_activity_games_unavailable_message_learn_more_action'))
              .fontSize(14).fontColor(wikiTheme.paper).onClick(() => {
                this.showUnavailableMessage = false
                this.openLearnMore(true)
              })
          }.padding(16).width('100%').backgroundColor(wikiTheme.primary)
        }
      }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
        .bindSheet(this.showArchivePicker, this.archiveSheet(), {
          height: 430, showClose: false, backgroundColor: wikiTheme.paper,
          onDisappear: () => { this.showArchivePicker = false }
        })
    }.hideTitleBar(true).backgroundColor(wikiTheme.paper)
      .onReady((context: NavDestinationContext) => { this.pathStack = context.pathStack })
  }
}
