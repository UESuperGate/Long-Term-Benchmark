import { Task } from '../../sdk/Sdk';
import { GamesModulePromptCard, WikiGameCard } from '../model/Card';
import {
  CompletedGameState, InProgressGameState, OnThisDayCardGameState, PreviewGameState, WikiGame
} from './WikiGame';

export type GameActionCallback = (game: WikiGame) => void;

export class GamesModule {
  static readonly PROMPT_TITLE: string = 'Want to play more games?';
  static readonly PROMPT_SUBTITLE: string = 'Go to the games hub';
  static readonly PROMPT_BUTTON_TEXT: string = 'Games hub';

  static buttonText(state: OnThisDayCardGameState): string {
    if (state instanceof PreviewGameState) {
      return "Play today's game";
    }
    if (state instanceof InProgressGameState) {
      return "Continue today's game";
    }
    if (state instanceof CompletedGameState) {
      return 'Review results';
    }
    return "Play today's game";
  }

  static stateKey(state: OnThisDayCardGameState): string {
    return state.kind();
  }

  static clickGameEventCard(card: WikiGameCard, eventIndex: number, onActionClick: GameActionCallback): void {
    onActionClick(card.wikiGame);
  }

  static clickActionButton(card: WikiGameCard, onActionClick: GameActionCallback): void {
    onActionClick(card.wikiGame);
  }

  static clickPromptButton(card: GamesModulePromptCard, onGoToGamesHubClick: Task): void {
    onGoToGamesHubClick();
  }
}
