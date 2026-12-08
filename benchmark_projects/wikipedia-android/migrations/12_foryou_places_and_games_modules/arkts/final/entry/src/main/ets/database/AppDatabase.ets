import { DailyGameHistoryDao } from '../games/db/DailyGameHistoryDao';
import { DailyGameHistoryStore, DateProvider } from '../sdk/Sdk';

export class TopicInterestEntity {
  readonly topicId: string;
  readonly title: string;

  constructor(topicId: string, title: string) {
    this.topicId = topicId;
    this.title = title;
  }
}

export class TopicInterestDao {
  private readonly items: TopicInterestEntity[];

  constructor(items: TopicInterestEntity[]) {
    this.items = items;
  }

  getAllRandom(): TopicInterestEntity[] {
    return this.items.slice();
  }

  hasAnyTopics(): boolean {
    return this.items.length > 0;
  }
}

export class AppDatabase {
  private readonly topicDao: TopicInterestDao;
  private readonly dailyGameDao: DailyGameHistoryDao;

  constructor(
    store: DailyGameHistoryStore,
    dateProvider: DateProvider,
    topicInterests: TopicInterestEntity[]
  ) {
    this.topicDao = new TopicInterestDao(topicInterests);
    this.dailyGameDao = new DailyGameHistoryDao(store, dateProvider);
  }

  topicInterestDao(): TopicInterestDao {
    return this.topicDao;
  }

  dailyGameHistoryDao(): DailyGameHistoryDao {
    return this.dailyGameDao;
  }
}
