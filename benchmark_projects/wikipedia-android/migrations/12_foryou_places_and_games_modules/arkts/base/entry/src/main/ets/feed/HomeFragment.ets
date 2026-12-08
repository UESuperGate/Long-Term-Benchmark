import { TestKitchenAdapter } from '../analytics/testkitchen/TestKitchenAdapter';
import { HistoryEntry } from '../history/HistoryEntry';
import { Cancellable, Extras } from '../sdk/Sdk';
import { FeedbackUtil } from '../util/FeedbackUtil';
import { WikipediaApp } from '../WikipediaApp';
import { ForYouContentState, HomeTab, HomeViewModel } from './HomeViewModel';
import { Card, ForYouCard } from './model/Card';

export class HomeFragment {
  readonly viewModel: HomeViewModel;
  private readonly instrument = WikipediaApp.getInstance().testKitchenClient.getInstrument('apps-feed');
  private readonly cardImpressions: string[] = [];
  private observer: Cancellable | null = null;

  constructor(viewModel: HomeViewModel = new HomeViewModel()) {
    this.viewModel = viewModel;
  }

  onStart(): void {
    this.observer = this.viewModel.observe(() => {
      this.renderState(this.viewModel.forYouState);
    });
  }

  private renderState(state: ForYouContentState): void {
    if (this.viewModel.selectedTab !== HomeTab.FOR_YOU || state.isInitialLoading) {
      return;
    }
    for (let index = 0; index < state.modules.length; index++) {
      const mod = state.modules[index];
      if (mod.cards.length > 0) {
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

  onHideForYouCard(card: ForYouCard): void {
    this.instrument.submitInteraction('click', card.cardTypeName(), 'feed_overflow', 'card_hide');
    this.viewModel.hideForYouCard(card);
    FeedbackUtil.makeSnackbar('menu_feed_card_dismissed')
      .setAction('explore_feed_header_overflow_hide_module_message_action', () => {
        this.instrument.submitInteraction('click', card.cardTypeName(), 'feed_overflow', 'undo_card_hide');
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
