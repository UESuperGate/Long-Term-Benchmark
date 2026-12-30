import { mockOnThisDayGameQuestions, OnThisDayGameEvent, OnThisDayGameQuestion } from '../model/OnThisDayGamePlayPage/OnThisDayGameQuestion'

export interface OnThisDayGamePlayArgs {
  gameStatus?: number
  date?: number
  wikiSite?: string
  invokeSource?: string
}

@ObservedV2
export class OnThisDayGamePlayPageViewModel {
  @Trace phase: string = 'loading'
  @Trace index: number = 0
  @Trace selectedCard: number = 0
  @Trace answers: boolean[] = []
  @Trace questions: OnThisDayGameQuestion[] = mockOnThisDayGameQuestions
  @Trace dateText: string = ''
  @Trace errorMessage: string = ''
  @Trace correct: boolean = false

  initialize(dateSeconds?: number): void {
    this.phase = 'loading'
    this.index = 0
    this.selectedCard = 0
    this.answers = []
    this.correct = false
    this.errorMessage = ''
    const date = dateSeconds ? new Date(dateSeconds * 1000) : new Date()
    this.dateText = date.toLocaleDateString(undefined, { month: 'long', day: 'numeric' })
    // TODO(data-layer): fetch the selected date's event pairings and saved game state from OnThisDayGameProvider.
    this.questions = mockOnThisDayGameQuestions
    this.phase = this.questions.length > 0 ? 'question' : 'error'
  }

  retry(dateSeconds?: number): void {
    this.initialize(dateSeconds)
  }

  currentQuestion(): OnThisDayGameQuestion {
    return this.questions[this.index]
  }

  event(card: number): OnThisDayGameEvent {
    return card === 1 ? this.currentQuestion().first : this.currentQuestion().second
  }

  choose(card: number): void {
    if (this.phase === 'question') {
      this.selectedCard = card
    }
  }

  correctCard(): number {
    return this.currentQuestion().first.year < this.currentQuestion().second.year ? 1 : 2
  }

  status(card: number): string {
    if (this.phase !== 'revealed') {
      return 'pending'
    }
    if (card === this.correctCard()) {
      return 'correct'
    }
    return this.correct ? 'pending' : 'incorrect'
  }

  scoreStatus(slot: number): string {
    if (slot < this.answers.length) {
      return this.answers[slot] ? 'correct' : 'incorrect'
    }
    return 'pending'
  }

  submitOrAdvance(): string {
    if (this.phase === 'question' && this.selectedCard !== 0) {
      this.correct = this.selectedCard === this.correctCard()
      this.answers = [...this.answers, this.correct]
      this.phase = 'revealed'
      return this.correct ? 'correct' : 'incorrect'
    }
    if (this.phase === 'revealed') {
      if (this.index >= this.questions.length - 1) {
        this.phase = 'ended'
        return 'ended'
      }
      this.index += 1
      this.selectedCard = 0
      this.correct = false
      this.phase = 'question'
      return 'next'
    }
    return 'none'
  }
}
