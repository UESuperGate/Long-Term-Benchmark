import { ServiceFactory } from '../../dataclient/ServiceFactory';
import { WikiSite } from '../../dataclient/WikiSite';
import {
  CompletedGameState, InProgressGameState, OnThisDayCardGameState, PreviewGameState
} from '../../feed/wikigames/WikiGame';
import { Callback, LocalDateParts, OnThisDayResponse } from '../../sdk/Sdk';
import { Prefs } from '../../settings/Prefs';
import { WikipediaApp } from '../../WikipediaApp';
import { DailyGameHistory } from '../db/DailyGameHistory';
import { WikiGames } from '../WikiGames';
import { OnThisDayEvent } from './OnThisDay';

export class EventPair {
  readonly first: OnThisDayEvent;
  readonly second: OnThisDayEvent;

  constructor(first: OnThisDayEvent, second: OnThisDayEvent) {
    this.first = first;
    this.second = second;
  }
}

export class OnThisDayGameProvider {
  private static readonly YEAR_REGEX: RegExp = new RegExp('.*\\b\\d{1,4}\\b.*');

  static getGameEvents(
    wikiSite: WikiSite,
    date: LocalDateParts,
    callback: Callback<OnThisDayEvent[]>
  ): void {
    const currentMonth = date.month;
    const currentDay = date.day;
    ServiceFactory.getRest(wikiSite).getOnThisDay(currentMonth, currentDay, (response: OnThisDayResponse | null, error: Error | null) => {
      if (error !== null || response === null) {
        callback(null, error ?? new Error('onThisDay failed'));
        return;
      }
      const seenYears: number[] = [];
      const allEvents: OnThisDayEvent[] = [];
      for (let i = 0; i < response.events.length; i++) {
        const ev = OnThisDayEvent.fromModel(response.events[i]);
        if (ev.year > 0 && ev.year <= date.year && !OnThisDayGameProvider.YEAR_REGEX.test(ev.text)) {
          if (seenYears.indexOf(ev.year) < 0) {
            seenYears.push(ev.year);
            allEvents.push(ev);
          }
        }
      }
      OnThisDayGameProvider.shuffleDeterministic(allEvents, currentMonth * 100 + currentDay);
      const copy = allEvents.slice();
      const events: OnThisDayEvent[] = [];
      if (copy.length > 0) {
        const count = Prefs.getOtdGameQuestionsPerDay();
        for (let index = 0; index < count; index++) {
          const event1 = allEvents.length > 0 ? allEvents.shift()! : copy[index % copy.length];
          const yearSpread = Math.max(Math.trunc(390 - 0.19043 * event1.year), 5);
          let event2: OnThisDayEvent | null = null;
          for (let j = 0; j < allEvents.length; j++) {
            if (Math.abs(event1.year - allEvents[j].year) <= yearSpread) {
              event2 = allEvents[j];
              break;
            }
          }
          if (event2 === null && allEvents.length > 0) {
            let minDiff = Number.MAX_SAFE_INTEGER;
            for (let j = 0; j < allEvents.length; j++) {
              const diff = Math.abs(event1.year - allEvents[j].year);
              if (diff < minDiff) {
                minDiff = diff;
                event2 = allEvents[j];
              }
            }
          }
          if (event2 === null) {
            for (let j = 0; j < copy.length; j++) {
              if (copy[j].year !== event1.year) {
                event2 = copy[j];
                break;
              }
            }
          }
          if (event2 !== null) {
            events.push(event1);
            events.push(event2);
            const removeIdx = allEvents.indexOf(event2);
            if (removeIdx >= 0) {
              allEvents.splice(removeIdx, 1);
            }
          }
        }
      }
      callback(events, null);
    });
  }

  static getGameState(
    wikiSite: WikiSite,
    date: LocalDateParts,
    skipLoadingEvents: boolean,
    callback: Callback<OnThisDayCardGameState>
  ): void {
    const dao = WikipediaApp.getInstance().database.dailyGameHistoryDao();
    const gameHistory = dao.findGameHistoryByDate(
      WikiGames.WHICH_CAME_FIRST.ordinal,
      wikiSite.languageCode,
      date.year,
      date.month,
      date.day
    );

    const buildState = (events: OnThisDayEvent[]): OnThisDayCardGameState => {
      let questionIndex = 0;
      if (gameHistory !== null) {
        questionIndex = gameHistory.status === DailyGameHistory.GAME_COMPLETED
          ? gameHistory.currentQuestionIndex - 1
          : gameHistory.currentQuestionIndex;
      }
      const pair = OnThisDayGameProvider.eventPairForQuestion(events, questionIndex);
      if (gameHistory !== null && gameHistory.status === DailyGameHistory.GAME_COMPLETED) {
        return new CompletedGameState(
          wikiSite.languageCode,
          gameHistory.score,
          Prefs.getOtdGameQuestionsPerDay(),
          dao.getCurrentStreak(WikiGames.WHICH_CAME_FIRST.ordinal, wikiSite.languageCode),
          pair.first,
          pair.second
        );
      } else if (gameHistory !== null && gameHistory.status === DailyGameHistory.GAME_IN_PROGRESS) {
        return new InProgressGameState(
          wikiSite.languageCode,
          gameHistory.currentQuestionIndex,
          pair.first,
          pair.second
        );
      }
      return new PreviewGameState(wikiSite.languageCode, pair.first, pair.second);
    };

    if (skipLoadingEvents) {
      callback(buildState([]), null);
      return;
    }
    OnThisDayGameProvider.getGameEvents(wikiSite, date, (events: OnThisDayEvent[] | null, error: Error | null) => {
      if (error !== null || events === null) {
        callback(null, error ?? new Error('onThisDay failed'));
        return;
      }
      callback(buildState(events), null);
    });
  }

  static eventPairForQuestion(events: OnThisDayEvent[], questionIndex: number): EventPair {
    const firstIndex = questionIndex * 2;
    const secondIndex = firstIndex + 1;
    if (firstIndex < 0 || secondIndex >= events.length) {
      return new EventPair(new OnThisDayEvent(), new OnThisDayEvent());
    }
    return new EventPair(events[firstIndex], events[secondIndex]);
  }

  private static shuffleDeterministic(list: OnThisDayEvent[], seed: number): void {
    let state = seed >>> 0;
    for (let i = list.length - 1; i >= 1; i--) {
      state = (Math.imul(state, 1664525) + 1013904223) >>> 0;
      const j = (state >>> 16) % (i + 1);
      const tmp = list[i];
      list[i] = list[j];
      list[j] = tmp;
    }
  }
}
