export type OnThisDayMenuState = 'loading' | 'started' | 'current' | 'ended' | 'error'

@ObservedV2
export class OnThisDayGameMainMenuPageViewModel {
  @Trace state: OnThisDayMenuState = 'started'
  @Trace dateText: string = ''
  @Trace isArchiveGame: boolean = false
  @Trace currentQuestionIndex: number = 0
  @Trace correctAnswers: number = 0
  @Trace totalQuestions: number = 5
  @Trace errorMessage: string = ''
  @Trace currentDate: Date = new Date()
  wikiSite: string = 'en'
  invokeSource: string = ''

  initialize(gameStatus: number, dateSeconds?: number, wikiSite?: string, invokeSource?: string): void {
    this.wikiSite = wikiSite ?? 'en'
    this.invokeSource = invokeSource ?? ''
    this.currentDate = dateSeconds === undefined ? new Date() : new Date(dateSeconds * 1000)
    this.updateDate(this.currentDate)
    // TODO(data-layer): load game history and events. The first game starts at question zero.
    this.state = gameStatus === 1 ? 'ended' : 'started'
  }

  updateDate(date: Date): void {
    this.currentDate = date
    this.dateText = date.toLocaleDateString(undefined, { year: 'numeric', month: 'long', day: 'numeric' })
    const today = new Date()
    this.isArchiveGame = new Date(date.getFullYear(), date.getMonth(), date.getDate()).getTime() <
      new Date(today.getFullYear(), today.getMonth(), today.getDate()).getTime()
  }

  message(): Resource {
    if (this.state === 'current') {
      return $r('app.string.on_this_day_game_current_progress_message', this.currentQuestionIndex + 1)
    }
    if (this.state === 'ended') {
      return $r('app.string.on_this_day_game_score_message', this.correctAnswers, this.totalQuestions)
    }
    return $r('app.string.on_this_day_game_splash_message')
  }

  primaryLabel(): Resource {
    if (this.state === 'ended') {
      return $r('app.string.on_this_day_game_review_results_btn_text')
    }
    if (this.state === 'current') {
      return this.isArchiveGame ? $r('app.string.on_this_day_game_continue_playing_btn_text') :
        $r('app.string.on_this_day_game_continue_btn_text')
    }
    return $r('app.string.on_this_day_game_entry_dialog_button')
  }

  retry(): void {
    // TODO(data-layer): reload the game state from the provider and local history.
    this.state = 'loading'
    this.state = 'started'
  }

  archiveStartDate(): Date {
    return this.wikiSite === 'de' ? new Date(2025, 1, 20) : new Date(2025, 4, 21)
  }
}
