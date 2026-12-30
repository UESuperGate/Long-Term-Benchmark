export class GameStatistics {
  totalGamesPlayed: number = 0
  averageScore?: number
  currentStreak: number = 0
  bestStreak: number = 0
}

export interface WikiGameState {
  status: string
  data?: GameStatistics
  error?: string
}

export interface WikiErrorClickEvents {
  retryClickListener?: () => void
  backClickListener?: () => void
  nextClickListener?: () => void
  loginClickListener?: () => void
}
