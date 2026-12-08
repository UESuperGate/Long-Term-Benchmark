import { TestKitchenAdapter } from '../analytics/testkitchen/TestKitchenAdapter';
import { InvokeSource } from '../Constants';
import { DailyGameHistory } from '../games/db/DailyGameHistory';
import { HistoryEntry } from '../history/HistoryEntry';
import { Cancellable, Extras } from '../sdk/Sdk';
import { FeedbackUtil } from '../util/FeedbackUtil';
import { WikipediaApp } from '../WikipediaApp';
import { ForYouContentState, HomeTab, HomeViewModel } from './HomeViewModel';
import { Card, ForYouCard, PlacesOfInterestLocationPromptCard, WikiGameCard } from './model/Card';
import {
  CompletedGameState, InProgressGameState, OnThisDayWikiGame, PreviewGameState, WikiGame
} from './wikigames/WikiGame';

export class HomeFragment {
  readonly viewModel: HomeViewModel;
  private readonly instrument = WikipediaApp.getInstance().testKitchenClient.getInstrument('apps-feed');
  private readonly cardImpressions: string[] = [];
  private observer: Cancellable | null = null;
  private isResumed: boolean = false;

  constructor(viewModel: HomeViewModel = new HomeViewModel()) {
    this.viewModel = viewModel;
  }

  onStart(): void {
    this.isResumed = true;
    this.observer = this.viewModel.observe(() => {
      this.renderState(this.viewModel.forYouState);
    });
  }

  onResume(): void {
    this.isResumed = true;
    this.renderState(this.viewModel.forYouState);
  }

  onPause(): void {
    this.isResumed = false;
  }

  private renderState(state: ForYouContentState): void {
    if (!this.isResumed || this.viewModel.selectedTab !== HomeTab.FOR_YOU || state.isInitialLoading) {
      return;
    }
    for (let index = 0; index < state.modules.length; index++) {
      const mod = state.modules[index];
      if (mod.kind === 'PLACES_OF_INTEREST') {
        if (mod.isLoading) {
          continue;
        }
        if (!mod.hasLocationPermission) {
          this.onCardImpression(new PlacesOfInterestLocationPromptCard(), index);
        } else if (mod.cards.length > 0) {
          this.onCardImpression(mod.cards[0], index);
        }
      } else if (mod.kind === 'GAMES') {
        if (mod.isLoading) {
          continue;
        }
        if (mod.cards.length > 0 && mod.cards[0] instanceof WikiGameCard) {
          this.onCardImpression(mod.cards[0], index);
        }
      } else if (mod.cards.length > 0) {
        this.onCardImpression(mod.cards[0], index);
      }
    }
  }

  onCardImpression(card: Card, index: number): void {
    const key = card.hideKey();
    if (this.cardImpressions.indexOf(key) < 0) {
      this.cardImpressions.push(key);
      const ctx: Record<string, Object | null> = { 'card_index': index };
      this.instrument.submitInteraction('impression', card.cardTypeName(), null, null, null, ctx);
    }
  }

  selectLanguage(langCode: string): void {
    const ctx: Record<string, Object | null> = {
      'selected_tab': this.viewModel.selectedTab,
      'language_code': langCode
    };
    this.instrument.submitInteraction('click', 'language_menu', null, 'language_change', null, ctx);
    this.viewModel.updateLanguage(langCode);
  }

  onPlacesTeaserClick(): void {
    this.instrument.submitInteraction('click', 'PlacesOfInterestLocationPromptCard', null, 'go_to_places');
    WikipediaApp.getInstance().activities.startActivity('PlacesActivity');
  }

  onPageClick(card: Card, historyEntry: HistoryEntry): void {
    this.instrument.submitInteraction(
      'click',
      card.cardTypeName(),
      null,
      'article_open',
      TestKitchenAdapter.getPageData(historyEntry.title),
      null
    );
    const extras: Extras = {
      'title': historyEntry.title.text,
      'language': historyEntry.title.wikiSite().languageCode,
      'source': historyEntry.source
    };
    WikipediaApp.getInstance().activities.startActivity('PageActivity', extras);
  }

  onGameActionClick(wikiGame: WikiGame): void {
    if (wikiGame instanceof OnThisDayWikiGame) {
      const otdGame = wikiGame as OnThisDayWikiGame;
      const st = otdGame.state;
      const gameStatus = st instanceof CompletedGameState
        ? DailyGameHistory.GAME_COMPLETED
        : DailyGameHistory.GAME_IN_PROGRESS;
      let elementId = 'play_click';
      if (st instanceof InProgressGameState) {
        elementId = 'continue_click';
      } else if (st instanceof CompletedGameState) {
        elementId = 'review_click';
      } else if (st instanceof PreviewGameState) {
        elementId = 'play_click';
      }
      const ctx: Record<string, Object | null> = { 'game': otdGame.game().name };
      this.instrument.submitInteraction('click', 'WikiGameCard', null, elementId, null, ctx);
      const extras: Extras = {
        'invokeSource': InvokeSource.FEED.value,
        'language': this.viewModel.wikiSite.languageCode,
        'gameStatus': gameStatus
      };
      WikipediaApp.getInstance().activities.startActivity('OnThisDayGameActivity', extras);
    }
  }

  onGoToGamesHubClick(): void {
    this.instrument.submitInteraction('click', 'GamesModulePromptCard', null, 'go_to_games_hub');
    WikipediaApp.getInstance().activities.startActivity('GamesHubActivity');
  }

  onHideForYouCard(card: ForYouCard): void {
    this.instrument.submitInteraction('click', card.cardTypeName(), 'feed_overflow', 'card_hide');
    this.viewModel.hideForYouCard(card);
    FeedbackUtil.makeSnackbar('menu_feed_card_dismissed')
      .setAction('explore_feed_header_overflow_hide_module_message_action', () => {
        this.instrument.submitInteraction('click', card.cardTypeName(), 'feed_overflow', 'undo_card_hide');
        this.viewModel.restoreForYouCard(card);
      })
      .show();
  }

  onHideModule(moduleKey: string): void {
    this.instrument.submitInteraction('click', moduleKey, 'feed_overflow', 'module_hide');
    this.viewModel.hideModule(moduleKey);
    FeedbackUtil.makeSnackbar('explore_feed_header_overflow_hide_module_message')
      .setAction('explore_feed_header_overflow_hide_module_message_action', () => {
        this.instrument.submitInteraction('click', moduleKey, 'feed_overflow', 'undo_module_hide');
        this.viewModel.restoreModule(moduleKey);
      })
      .show();
  }

  onDestroy(): void {
    if (this.observer !== null) {
      this.observer.cancel();
    }
    this.viewModel.cleanup();
  }
}
