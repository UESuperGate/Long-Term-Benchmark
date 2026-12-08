export class DailyGameHistory {
  static readonly GAME_IN_PROGRESS: number = 0;
  static readonly GAME_COMPLETED: number = 1;

  readonly id: number;
  readonly gameName: number;
  readonly language: string;
  readonly year: number;
  month: number;
  day: number;
  score: number;
  playType: number;
  gameData: string | null;
  status: number;
  currentQuestionIndex: number;

  constructor(
    id: number = 0,
    gameName: number = 0,
    language: string = 'en',
    year: number = 2026,
    month: number = 7,
    day: number = 1,
    score: number = 0,
    playType: number = 0,
    gameData: string | null = null,
    status: number = DailyGameHistory.GAME_IN_PROGRESS,
    currentQuestionIndex: number = 0
  ) {
    this.id = id;
    this.gameName = gameName;
    this.language = language;
    this.year = year;
    this.month = month;
    this.day = day;
    this.score = score;
    this.playType = playType;
    this.gameData = gameData;
    this.status = status;
    this.currentQuestionIndex = currentQuestionIndex;
  }
}
