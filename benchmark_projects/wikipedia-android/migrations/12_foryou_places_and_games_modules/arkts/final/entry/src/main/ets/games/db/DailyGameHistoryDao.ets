import { Cancellable, DailyGameHistoryRecord, DailyGameHistoryStore, DateProvider } from '../../sdk/Sdk';
import { PlayTypes } from '../WikiGames';
import { DailyGameHistory } from './DailyGameHistory';

export type DailyGameHistoryListener = (record: DailyGameHistory | null) => void;

export class DailyGameHistoryDao {
  private readonly store: DailyGameHistoryStore;
  private readonly dateProvider: DateProvider;

  constructor(store: DailyGameHistoryStore, dateProvider: DateProvider) {
    this.store = store;
    this.dateProvider = dateProvider;
  }

  findGameHistoryByDate(
    gameName: number,
    language: string,
    year: number,
    month: number,
    day: number
  ): DailyGameHistory | null {
    const rec = this.store.findGameHistoryByDate(gameName, language, year, month, day);
    return rec !== null ? DailyGameHistoryDao.toEntity(rec) : null;
  }

  findGameHistoryByDateFlow(
    gameName: number,
    language: string,
    year: number,
    month: number,
    day: number,
    listener: DailyGameHistoryListener
  ): Cancellable {
    return this.store.observeGameHistoryByDate(gameName, language, year, month, day, (rec: DailyGameHistoryRecord | null) => {
      listener(rec !== null ? DailyGameHistoryDao.toEntity(rec) : null);
    });
  }

  getTotalGamesPlayed(gameName: number, language: string): number {
    return this.store.getTotalGamesPlayed(gameName, language);
  }

  getAverageScore(gameName: number, language: string): number | null {
    return this.store.getAverageScore(gameName, language);
  }

  getGameHistory(gameName: number, language: string): DailyGameHistory[] {
    return this.store.getGameHistory(gameName, language).map((r: DailyGameHistoryRecord) => DailyGameHistoryDao.toEntity(r));
  }

  getCurrentStreak(gameName: number, language: string): number {
    const history = this.getGameHistory(gameName, language)
      .filter((r: DailyGameHistory) => r.playType === PlayTypes.PLAYED_ON_SAME_DAY);
    if (history.length === 0) {
      return 0;
    }
    let streak = 0;
    const today = this.dateProvider.today();
    let expectedDay = DailyGameHistoryDao.dayIndex(today.year, today.month, today.day);
    for (let i = 0; i < history.length; i++) {
      const rec = history[i];
      const recDay = DailyGameHistoryDao.dayIndex(rec.year, rec.month, rec.day);
      if (recDay === expectedDay) {
        streak += 1;
        expectedDay -= 1;
      } else if (recDay < expectedDay) {
        break;
      }
    }
    return streak;
  }

  upsert(dailyGameHistory: DailyGameHistory): number {
    return this.store.upsert(DailyGameHistoryDao.toRecord(dailyGameHistory));
  }

  private static dayIndex(year: number, month: number, day: number): number {
    const y = month <= 2 ? year - 1 : year;
    const m = month <= 2 ? month + 9 : month - 3;
    return 365 * y + Math.floor(y / 4) - Math.floor(y / 100) + Math.floor(y / 400) +
      Math.floor((m * 306 + 5) / 10) + (day - 1);
  }

  static toEntity(rec: DailyGameHistoryRecord): DailyGameHistory {
    return new DailyGameHistory(
      rec.id,
      rec.gameName,
      rec.language,
      rec.year,
      rec.month,
      rec.day,
      rec.score,
      rec.playType,
      rec.gameData,
      rec.status,
      rec.currentQuestionIndex
    );
  }

  static toRecord(ent: DailyGameHistory): DailyGameHistoryRecord {
    return new DailyGameHistoryRecord(
      ent.id,
      ent.gameName,
      ent.language,
      ent.year,
      ent.month,
      ent.day,
      ent.score,
      ent.playType,
      ent.gameData,
      ent.status,
      ent.currentQuestionIndex
    );
  }
}
