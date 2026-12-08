import { PageTitle } from '../../page/PageTitle';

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
