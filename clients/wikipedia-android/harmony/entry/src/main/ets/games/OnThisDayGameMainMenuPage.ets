import { wikiTheme } from '../configuration/WikiTheme'
import { tintFilter } from '../configuration/IconTint'
import { WikiErrorView } from '../configuration/components/WikiErrorView/WikiErrorView'
import { OnThisDayGameToolbar } from './components/OnThisDayGamePage/OnThisDayGameToolbar'
import { onThisDayGameChrome } from './viewmodel/OnThisDayGamePageViewModel'
import { finishOnThisDayGame } from './OnThisDayGamePage'
import { OnThisDayGameMainMenuPageViewModel } from './viewmodel/OnThisDayGameMainMenuPageViewModel'

interface OnThisDayGameMenuArgs {
  gameStatus?: number
  date?: number
  wikiSite?: string
  invokeSource?: string
}

@Builder
export function OnThisDayGameMainMenuPageBuilder() {
  OnThisDayGameMainMenuPage()
}

@ComponentV2
export struct OnThisDayGameMainMenuPage {
  @Local private vm: OnThisDayGameMainMenuPageViewModel = new OnThisDayGameMainMenuPageViewModel()
  private pathStack: NavPathStack = new NavPathStack()
  private args: OnThisDayGameMenuArgs = {}

  private close(): void {
    finishOnThisDayGame(this.pathStack)
  }

  private openPrimary(): void {
    const destination = this.vm.state === 'ended' ? 'OnThisDayGameResultPage' : 'OnThisDayGamePlayPage'
    this.pathStack.replacePathByName(destination, this.args)
  }

  private openArchiveCalendar(): void {
    CalendarPickerDialog.show({
      start: this.vm.archiveStartDate(),
      end: new Date(),
      selected: new Date(),
      onAccept: (date: Date) => {
        const now = new Date()
        if (date.getTime() < this.vm.archiveStartDate().getTime() || date.getTime() > now.getTime()) {
          return
        }
        // TODO(data-layer): ignore dates already recorded in DailyGameHistory and show their score.
        this.vm.updateDate(date)
        this.args.date = Math.floor(date.getTime() / 1000)
        this.pathStack.replacePathByName('OnThisDayGamePlayPage', this.args)
      }
    })
  }

  build() {
    NavDestination() {
      Column() {
        OnThisDayGameToolbar({
          showDate: onThisDayGameChrome.showDate,
          dateText: onThisDayGameChrome.dateText,
          gameEnded: this.vm.state === 'ended',
          onClose: () => this.close()
        })
        Stack({ alignContent: Alignment.TopStart }) {
          if (this.vm.state === 'loading') {
            LoadingProgress().color(wikiTheme.paper).width(48).height(48).align(Alignment.Center)
          } else if (this.vm.state === 'error') {
            WikiErrorView({
              caught: this.vm.errorMessage,
              errorType: 'generic',
              retryForGenericError: true,
              iconColor: wikiTheme.paper,
              errorTextColor: wikiTheme.paper,
              retryClickListener: () => this.vm.retry(),
              backClickListener: () => this.close()
            }).align(Alignment.Center)
          } else {
            Column() {
              Text(this.vm.dateText).fontSize(16).lineHeight(24).fontColor(wikiTheme.paper)
                .textAlign(TextAlign.Center).margin({ top: 48 })
              Image($r('app.media.ic_today_24px')).supportSvg2(true)
                .colorFilter(tintFilter(wikiTheme.paper)).width(48).height(48).margin({ top: 80 })
                .accessibilityDescription($r('app.string.on_this_day_game_title'))
              Text($r('app.string.on_this_day_game_title')).fontSize(24).lineHeight(32)
                .fontFamily('serif').fontColor(wikiTheme.paper).textAlign(TextAlign.Center).margin({ top: 24 })
              Text(this.vm.message()).fontSize(16).lineHeight(24).fontColor(wikiTheme.paper)
                .textAlign(TextAlign.Center).width('100%').padding({ left: 16, right: 16 }).margin({ top: 8 })
              Button(this.vm.primaryLabel()).width('100%').height(48)
                .backgroundColor(wikiTheme.paper).fontColor(wikiTheme.progressive).margin({ top: 48 })
                .onClick(() => this.openPrimary())
              if (this.vm.state === 'ended' || (this.vm.state === 'current' && this.vm.isArchiveGame)) {
                Button($r('app.string.on_this_day_game_archive_btn_text')).width('100%').height(48)
                  .backgroundColor(Color.Transparent).fontColor(wikiTheme.paper)
                  .border({ width: 1, color: wikiTheme.paper }).margin({ top: 16 })
                  .onClick(() => this.openArchiveCalendar())
              }
            }.width('100%').height('100%').padding({ left: 16, right: 16 })
              .alignItems(HorizontalAlign.Center)
          }
        }.width('100%').layoutWeight(1).padding(16)
      }.width('100%').height('100%').backgroundColor(wikiTheme.progressive)
    }
    .hideTitleBar(true)
    .backgroundColor(wikiTheme.progressive)
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
      this.args = (ctx.pathInfo.param as OnThisDayGameMenuArgs | undefined) ?? {}
      this.vm.initialize(this.args.gameStatus ?? 0, this.args.date, this.args.wikiSite, this.args.invokeSource)
      onThisDayGameChrome.gameEnded = this.vm.state === 'ended'
      onThisDayGameChrome.showDate = false
    })
  }
}
