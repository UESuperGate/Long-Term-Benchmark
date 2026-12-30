import { ElementBackButton } from '../components/BackButton/BackButton'
import { ElementTopAppBar } from '../components/TopAppBar/TopAppBar'
import { ElementTextField } from '../components/TextField/TextField'
import { ElementConfirmationDialog } from '../components/ConfirmationDialog/ConfirmationDialog'
import { ElementSaveChangesDialog } from './components/SaveChangesDialog/SaveChangesDialog'
import { elementTheme } from '../components/ElementTheme'
import { CreatePollPageParams } from './model/CreatePollPage/CreatePollForm'
import { CreatePollPageViewModel } from './viewmodel/CreatePollPageViewModel'

@Builder
export function CreatePollPageBuilder() { CreatePollPage() }

@ComponentV2
export struct CreatePollPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: CreatePollPageViewModel = new CreatePollPageViewModel()

  private str(id: Resource): string {
    return this.getUIContext().getHostContext()?.resourceManager.getStringSync(id.id) ?? ''
  }
  private answerHint(index: number): string {
    return this.str($r('app.string.screen_create_poll_answer_hint')).replace('%1$d', (index + 1).toString())
  }
  private back(): void { if (this.vm.confirmBack()) this.pathStack.pop() }
  private async save(): Promise<void> {
    if (!this.vm.canSave()) return
    await this.vm.save()
    this.pathStack.pop()
  }
  private async deletePoll(): Promise<void> {
    this.vm.dismissDialogs()
    await this.vm.deletePoll()
    this.pathStack.pop()
  }

  @Builder
  private backButton() { ElementBackButton({ uiOnClick: () => this.back() }) }
  @Builder
  private saveButton() {
    Text(this.vm.isEdit() ? $r('app.string.action_done') : $r('app.string.action_create'))
      .fontSize(17).fontColor($r('app.color.compound_text_action_primary'))
      .opacity(this.vm.canSave() ? 1 : 0.4)
      .padding({ left: 12, right: 12, top: 10, bottom: 10 })
      .onClick(() => this.save())
  }
  @Builder
  private answerRow(answer: string, index: number) {
    Row({ space: 8 }) {
      ElementTextField({ value: answer, placeholder: this.answerHint(index),
        onValueChange: (value: string) => this.vm.setAnswer(index, value) }).layoutWeight(1)
      Image($r('app.media.ic_compound_delete')).width(24).height(24)
        .opacity(this.vm.canDeleteAnswer() ? 1 : 0.4)
        .accessibilityDescription(this.str($r('app.string.screen_create_poll_delete_option_a11y')).replace('%1$s', answer))
        .onClick(() => this.vm.removeAnswer(index))
    }.width('100%').padding({ left: 16, right: 16, top: 8, bottom: 8 })
  }
  @Builder
  private stepper() {
    Row({ space: 8 }) {
      Image($r('app.media.ic_compound_minus')).width(32).height(32).padding(4)
        .accessibilityDescription($r('app.string.a11y_create_poll_votes_allowed_decrease'))
        .opacity(this.vm.maxSelections > 1 ? 1 : 0.4)
        .onClick(() => this.vm.changeMaxSelections(-1))
      Text(this.vm.maxSelections.toString()).fontSize(17).padding({ left: 12, right: 12 })
      Image($r('app.media.ic_compound_plus')).width(32).height(32).padding(4)
        .accessibilityDescription($r('app.string.a11y_create_poll_votes_allowed_increase'))
        .opacity(this.vm.maxSelections < this.vm.answers.length ? 1 : 0.4)
        .onClick(() => this.vm.changeMaxSelections(1))
    }
  }
  @Builder
  private content() {
    List() {
      ListItem() {
        ElementTextField({ value: this.vm.question,
          label: this.str($r('app.string.screen_create_poll_question_desc')),
          placeholder: this.str($r('app.string.screen_create_poll_question_hint')),
          onValueChange: (value: string) => this.vm.setQuestion(value) })
          .padding({ left: 16, right: 16, top: 8, bottom: 8 })
      }
      ForEach(this.vm.answers, (answer: string, index: number) => {
        ListItem() { this.answerRow(answer, index) }
      }, (answer: string, index: number) => index.toString() + ':' + answer)
      if (this.vm.canAddAnswer()) {
        ListItem() {
          Row({ space: 16 }) {
            Image($r('app.media.ic_compound_plus')).width(24).height(24)
            Text($r('app.string.screen_create_poll_add_option_btn'))
              .fontSize(17).fontColor($r('app.color.compound_text_action_primary'))
          }.width('100%').padding(16).onClick(() => this.vm.addAnswer())
        }
      }
      ListItem() { Divider().width('100%') }
      ListItem() {
        Row() {
          Text($r('app.string.screen_create_poll_max_selections_headline')).fontSize(17)
            .fontColor($r('app.color.compound_text_primary')).layoutWeight(1)
          this.stepper()
        }.width('100%').padding(16)
      }
      ListItem() {
        Row() {
          Column({ space: 4 }) {
            Text($r('app.string.screen_create_poll_anonymous_headline')).fontSize(17)
              .fontColor($r('app.color.compound_text_primary'))
            Text($r('app.string.screen_create_poll_anonymous_desc')).fontSize(14)
              .fontColor($r('app.color.compound_text_secondary'))
          }.layoutWeight(1).alignItems(HorizontalAlign.Start)
          Toggle({ type: ToggleType.Switch, isOn: !this.vm.isDisclosed })
            .onChange((value: boolean) => {
              if (value === !this.vm.isDisclosed) return
              this.vm.toggleAnonymous()
            })
        }.width('100%').padding(16)
      }
      if (this.vm.isEdit()) {
        ListItem() {
          Text($r('app.string.action_delete_poll')).fontSize(17)
            .fontColor($r('app.color.compound_text_critical_primary'))
            .width('100%').padding(16).onClick(() => this.vm.requestDelete())
        }
      }
    }.width('100%').layoutWeight(1)
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.TopStart }) {
        Column() {
          ElementTopAppBar({
            titleStr: this.str(this.vm.isEdit() ? $r('app.string.screen_edit_poll_title') :
              $r('app.string.screen_create_poll_title')),
            navigationIcon: () => { this.backButton() }, actions: () => { this.saveButton() }
          })
          this.content()
        }.width('100%').height('100%')
        if (this.vm.showBackConfirmation) {
          ElementSaveChangesDialog({ onSaveClick: () => this.save(),
            onDiscardClick: () => { this.vm.dismissDialogs(); this.pathStack.pop() },
            onDismiss: () => this.vm.dismissDialogs() })
        }
        if (this.vm.showDeleteConfirmation) {
          ElementConfirmationDialog({
            title: this.str($r('app.string.screen_edit_poll_delete_confirmation_title')),
            content: this.str($r('app.string.screen_edit_poll_delete_confirmation')),
            onSubmitClick: () => this.deletePoll(), onDismiss: () => this.vm.dismissDialogs()
          })
        }
      }.width('100%').height('100%')
    }.hideTitleBar(true).backgroundColor(elementTheme.canvas())
      .onReady((ctx: NavDestinationContext) => {
        this.pathStack = ctx.pathStack
        this.vm.load(ctx.pathInfo.param as CreatePollPageParams)
      })
  }
}
