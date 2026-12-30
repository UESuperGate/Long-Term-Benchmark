import { RouteArgs } from './model/RouteArgs'
import { ElementBackButton } from '../components/BackButton/BackButton'
import { ElementTopAppBar } from '../components/TopAppBar/TopAppBar'
import { ElementConfirmationDialog } from '../components/ConfirmationDialog/ConfirmationDialog'
import { elementTheme } from '../components/ElementTheme'
import { PollHistoryAnswer, PollHistoryItem, PollHistoryPageParams } from './model/PollHistoryPage/PollHistoryItem'
import { PollHistoryPageViewModel } from './viewmodel/PollHistoryPageViewModel'
import { ElementPollTitleView } from '../components/PollTitleView/PollTitleView'
import { ElementEndPollConfirmationDialog } from './components/ConfirmationDialog3/ConfirmationDialog3'

@Builder
export function PollHistoryPageBuilder() { PollHistoryPage() }

@ComponentV2
export struct PollHistoryPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: PollHistoryPageViewModel = new PollHistoryPageViewModel()

  private str(id: Resource): string {
    return this.getUIContext().getHostContext()?.resourceManager.getStringSync(id.id) ?? ''
  }
  private voteNotice(item: PollHistoryItem): string {
    const count = item.answers.reduce((sum: number, answer: PollHistoryAnswer) => sum + answer.votesCount, 0)
    return this.str($r('app.string.common_poll_total_votes')).replace('%1$d', count.toString())
  }

  @Builder
  private backButton() { ElementBackButton({ uiOnClick: () => this.pathStack.pop() }) }
  @Builder
  private filterButton(filter: string, label: Resource) {
    Button(label).layoutWeight(1)
      .backgroundColor(this.vm.activeFilter === filter ? $r('app.color.compound_bg_action_primary_rest') :
        $r('app.color.compound_bg_subtle_secondary'))
      .fontColor(this.vm.activeFilter === filter ? $r('app.color.compound_text_on_solid_primary') :
        $r('app.color.compound_text_primary'))
      .onClick(() => this.vm.selectFilter(filter))
  }
  @Builder
  private answerRow(item: PollHistoryItem, answer: PollHistoryAnswer) {
    Row({ space: 12 }) {
      if (item.isMultipleSelection) {
        Checkbox({ name: answer.id, group: item.eventId }).select(answer.isSelected).hitTestBehavior(HitTestMode.None)
      } else {
        Radio({ value: answer.id, group: item.eventId }).checked(answer.isSelected).hitTestBehavior(HitTestMode.None)
      }
      Text(answer.text).fontSize(16).fontColor($r('app.color.compound_text_primary')).layoutWeight(1)
    }.width('100%').padding({ top: 8, bottom: 8 })
      .onClick(() => { if (answer.isEnabled) this.vm.selectAnswer(item, answer.id) })
  }
  @Builder
  private pollCard(item: PollHistoryItem) {
    Column({ space: 16 }) {
      Text(item.formattedDate).fontSize(14).fontColor($r('app.color.compound_text_secondary'))
      ElementPollTitleView({ title: item.question, isPollEnded: item.isEnded })
      Column({ space: 16 }) {
        ForEach(item.answers, (answer: PollHistoryAnswer) => {
          this.answerRow(item, answer)
        }, (answer: PollHistoryAnswer) => [answer.id, answer.text, String(answer.isSelected),
          String(answer.votesCount), String(answer.isEnabled)].join(':'))
      }.width('100%').alignItems(HorizontalAlign.Start)
      if (item.isEnded || item.isDisclosed) {
        Text(this.voteNotice(item)).fontSize(12).fontColor($r('app.color.compound_text_secondary'))
          .alignSelf(ItemAlign.End)
      } else {
        Text($r('app.string.common_poll_undisclosed_text')).fontSize(12)
          .fontColor($r('app.color.compound_text_secondary')).padding({ left: 34 })
      }
      if (item.isMine && item.isEditable) {
        Button($r('app.string.action_edit_poll')).width('100%')
          .onClick(() => this.pathStack.pushPathByName('CreatePollPage', { pollEventId: item.eventId } as RouteArgs))
      } else if (item.isMine && !item.isEnded) {
        Button($r('app.string.action_end_poll')).width('100%')
          .onClick(() => this.vm.requestEnd(item.eventId))
      }
    }.width('100%').alignItems(HorizontalAlign.Start).padding(16)
      .border({ width: 1, color: $r('app.color.compound_border_interactive_secondary'), radius: 12 })
      .margin({ top: 8, bottom: 8 })
  }
  @Builder
  private loadMore() {
    Button($r('app.string.action_load_more')).enabled(!this.vm.isLoading)
      .margin({ top: 24, bottom: 24 }).onClick(() => this.vm.loadMore())
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.TopStart }) {
        Column() {
          ElementTopAppBar({ titleStr: this.str($r('app.string.screen_polls_history_title')),
            navigationIcon: () => { this.backButton() } })
          if (this.vm.error) {
            Text($r('app.string.error_unknown')).fontSize(14)
              .fontColor($r('app.color.compound_text_critical_primary')).padding(8)
          }
          Row({ space: 0 }) {
            this.filterButton('ongoing', $r('app.string.screen_polls_history_filter_ongoing'))
            this.filterButton('past', $r('app.string.screen_polls_history_filter_past'))
          }.width('100%').padding({ left: 16, right: 16, top: 8, bottom: 8 })
          List() {
            if (this.vm.items().length === 0) {
              ListItem() {
                Column({ space: 24 }) {
                  Text(this.vm.activeFilter === 'past' ? $r('app.string.screen_polls_history_empty_past') :
                    $r('app.string.screen_polls_history_empty_ongoing'))
                    .fontSize(17).fontColor($r('app.color.compound_text_secondary'))
                    .textAlign(TextAlign.Center).width('100%')
                  if (this.vm.hasMoreToLoad) { this.loadMore() }
                }.width('100%').justifyContent(FlexAlign.Center).padding({ left: 16, right: 16, bottom: 24 })
              }
            } else {
              ForEach(this.vm.items(), (item: PollHistoryItem) => {
                ListItem() { Row() { this.pollCard(item) }.width('100%').padding({ left: 16, right: 16 }) }
              }, (item: PollHistoryItem) => [item.eventId, item.formattedDate, item.question,
                String(item.isEnded), String(item.isDisclosed), String(item.isMine), String(item.isEditable),
                String(item.isMultipleSelection), String(item.maxSelections),
                item.answers.map((a: PollHistoryAnswer) => [a.id, a.text, String(a.votesCount),
                  String(a.isSelected), String(a.isEnabled)].join(':')).join(',')].join(':'))
              if (this.vm.hasMoreToLoad) {
                ListItem() { Row() { this.loadMore() }.width('100%').justifyContent(FlexAlign.Center) }
              }
            }
          }.width('100%').layoutWeight(1)
        }.width('100%').height('100%')
        if (this.vm.confirmingEventId) {
          // OVERLAY: ConfirmationDialog3 end-poll confirmation.
          ElementEndPollConfirmationDialog({ onConfirm: () => this.vm.confirmEnd(),
            onDismiss: () => this.vm.cancelEnd() })
        }
      }.width('100%').height('100%')
    }.hideTitleBar(true).backgroundColor(elementTheme.canvas())
      .onReady((ctx: NavDestinationContext) => {
        this.pathStack = ctx.pathStack
        this.vm.load(ctx.pathInfo.param as PollHistoryPageParams)
      })
  }
}
