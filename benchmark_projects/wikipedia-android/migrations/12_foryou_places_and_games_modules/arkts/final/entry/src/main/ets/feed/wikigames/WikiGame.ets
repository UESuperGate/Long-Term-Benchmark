import { OnThisDayEvent } from '../../games/onthisday/OnThisDay';
import { WikiGameEntry, WikiGames } from '../../games/WikiGames';

export abstract class OnThisDayCardGameState {
  abstract readonly langCode: string;
  abstract readonly event1: OnThisDayEvent;
  abstract readonly event2: OnThisDayEvent;

  abstract kind(): string;
}

export class PreviewGameState extends OnThisDayCardGameState {
  readonly langCode: string;
  readonly event1: OnThisDayEvent;
  readonly event2: OnThisDayEvent;

  constructor(langCode: string, event1: OnThisDayEvent, event2: OnThisDayEvent) {
    super();
    this.langCode = langCode;
    this.event1 = event1;
    this.event2 = event2;
  }

  kind(): string {
    return 'preview';
  }
}

export class InProgressGameState extends OnThisDayCardGameState {
  readonly langCode: string;
  readonly currentQuestion: number;
  readonly event1: OnThisDayEvent;
  readonly event2: OnThisDayEvent;

  constructor(
    langCode: string,
    currentQuestion: number,
    event1: OnThisDayEvent = new OnThisDayEvent(),
    event2: OnThisDayEvent = new OnThisDayEvent()
  ) {
    super();
    this.langCode = langCode;
    this.currentQuestion = currentQuestion;
    this.event1 = event1;
    this.event2 = event2;
  }

  kind(): string {
    return 'in_progress';
  }
}

export class CompletedGameState extends OnThisDayCardGameState {
  readonly langCode: string;
  readonly score: number;
  readonly totalQuestions: number;
  readonly currentStreak: number;
  readonly event1: OnThisDayEvent;
  readonly event2: OnThisDayEvent;

  constructor(
    langCode: string,
    score: number,
    totalQuestions: number,
    currentStreak: number = 0,
    event1: OnThisDayEvent = new OnThisDayEvent(),
    event2: OnThisDayEvent = new OnThisDayEvent()
  ) {
    super();
    this.langCode = langCode;
    this.score = score;
    this.totalQuestions = totalQuestions;
    this.currentStreak = currentStreak;
    this.event1 = event1;
    this.event2 = event2;
  }

  kind(): string {
    return 'completed';
  }
}

export abstract class WikiGame {
  abstract game(): WikiGameEntry;
}

export class OnThisDayWikiGame extends WikiGame {
  readonly state: OnThisDayCardGameState;

  constructor(state: OnThisDayCardGameState) {
    super();
    this.state = state;
  }

  game(): WikiGameEntry {
    return WikiGames.WHICH_CAME_FIRST;
  }
}
