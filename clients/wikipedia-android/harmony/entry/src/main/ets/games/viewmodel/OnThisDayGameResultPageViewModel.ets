import { GameResultArticle } from '../model/OnThisDayGameResultPage/GameResultArticle'

export type GameResultState = 'loading' | 'ended' | 'error'

@ObservedV2
export class OnThisDayGameResultPageViewModel {
  @Trace state: GameResultState = 'ended'
  @Trace dateText: string = ''
  @Trace countdown: string = '00:00:00'
  @Trace score: number = 0
  @Trace totalQuestions: number = 5
  @Trace articles: GameResultArticle[] = []
  @Trace totalGamesPlayed: number = 0
  @Trace currentStreak: number = 0
  @Trace bestStreak: number = 0
  @Trace averageScore: number = 0
  @Trace loggedIn: boolean = false
  @Trace errorMessage: string = ''
  @Trace currentDate: Date = new Date()
  wikiSite: string = 'en'

  initialize(dateSeconds?: number, wikiSite?: string): void {
    this.wikiSite = wikiSite ?? 'en'
    this.currentDate = dateSeconds === undefined ? new Date() : new Date(dateSeconds * 1000)
    this.dateText = this.currentDate.toLocaleDateString(undefined, { month: 'long', day: 'numeric' })
    this.updateCountdown()
    // TODO(data-layer): obtain GameEnded state, game statistics, articles, login state and errors.
    this.state = 'ended'
  }

  updateCountdown(): void {
    const now = new Date()
    const next = new Date(now.getFullYear(), now.getMonth(), now.getDate() + 1)
    const seconds = Math.max(0, Math.floor((next.getTime() - now.getTime()) / 1000))
    const hours = Math.floor(seconds / 3600).toString().padStart(2, '0')
    const minutes = Math.floor((seconds % 3600) / 60).toString().padStart(2, '0')
    const remainder = (seconds % 60).toString().padStart(2, '0')
    this.countdown = `${hours}:${minutes}:${remainder}`
  }

  cardColor(): Resource {
    if (this.score <= 2) return $r('app.color.yellow500')
    if (this.score <= 4) return $r('app.color.orange500')
    return $r('app.color.green600')
  }

  archiveStartDate(): Date {
    return this.wikiSite === 'de' ? new Date(2025, 1, 20) : new Date(2025, 4, 21)
  }

  retry(): void {
    // TODO(data-layer): reload game result and statistics from the provider and local history.
    this.state = 'loading'
    this.state = 'ended'
  }
}
