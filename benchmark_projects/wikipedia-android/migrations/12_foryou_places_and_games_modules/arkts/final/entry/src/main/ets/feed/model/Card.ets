import { PageTitle } from '../../page/PageTitle';
import { WikiGame } from '../wikigames/WikiGame';

export abstract class Card {
  abstract cardTypeName(): string;

  hideKey(): string {
    return this.cardTypeName();
  }
}

export abstract class ForYouCard extends Card {}

export class EmptyForYouCard extends ForYouCard {
  cardTypeName(): string {
    return 'EmptyForYouCard';
  }
}

export class BasedOnInterestCard extends ForYouCard {
  readonly title: PageTitle;
  readonly interestTopicId: string | null;

  constructor(title: PageTitle, interestTopicId: string | null = null) {
    super();
    this.title = title;
    this.interestTopicId = interestTopicId;
  }

  cardTypeName(): string {
    return 'BasedOnInterestCard';
  }

  hideKey(): string {
    return `BasedOnInterestCard:${this.title.text}`;
  }
}

export class BecauseYouReadCard extends ForYouCard {
  readonly title: PageTitle;
  readonly sourceTitle: string;

  constructor(title: PageTitle, sourceTitle: string) {
    super();
    this.title = title;
    this.sourceTitle = sourceTitle;
  }

  cardTypeName(): string {
    return 'BecauseYouReadCard';
  }

  hideKey(): string {
    return `BecauseYouReadCard:${this.title.text}`;
  }
}

export class ContinueReadingCard extends ForYouCard {
  readonly title: PageTitle;
  readonly source: string;

  constructor(title: PageTitle, source: string) {
    super();
    this.title = title;
    this.source = source;
  }

  cardTypeName(): string {
    return 'ContinueReadingCard';
  }

  hideKey(): string {
    return `ContinueReadingCard:${this.title.text}`;
  }
}

export class PlacesOfInterestCard extends ForYouCard {
  readonly title: PageTitle;
  readonly distance: string;

  constructor(title: PageTitle, distance: string) {
    super();
    this.title = title;
    this.distance = distance;
  }

  cardTypeName(): string {
    return 'PlacesOfInterestCard';
  }

  hideKey(): string {
    return `PlacesOfInterestCard:${this.title.text}`;
  }
}

export class PlacesOfInterestLocationPromptCard extends Card {
  cardTypeName(): string {
    return 'PlacesOfInterestLocationPromptCard';
  }

  hideKey(): string {
    return 'PlacesOfInterestLocationPromptCard';
  }
}

export class WikiGameCard extends ForYouCard {
  readonly wikiGame: WikiGame;
  readonly date: string;

  constructor(wikiGame: WikiGame, date: string) {
    super();
    this.wikiGame = wikiGame;
    this.date = date;
  }

  cardTypeName(): string {
    return 'WikiGameCard';
  }

  hideKey(): string {
    return `WikiGameCard:${this.wikiGame.game().name}:${this.date}`;
  }
}

export class GamesModulePromptCard extends ForYouCard {
  cardTypeName(): string {
    return 'GamesModulePromptCard';
  }

  hideKey(): string {
    return 'GamesModulePromptCard';
  }
}
