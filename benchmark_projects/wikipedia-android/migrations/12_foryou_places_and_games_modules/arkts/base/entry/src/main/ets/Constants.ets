export class InvokeSource {
  static readonly FEED: InvokeSource = new InvokeSource('FEED');
  static readonly PLACES: InvokeSource = new InvokeSource('PLACES');
  static readonly GAME: InvokeSource = new InvokeSource('GAME');

  readonly value: string;

  private constructor(value: string) {
    this.value = value;
  }
}

export class Constants {
  static readonly SUGGESTION_REQUEST_ITEMS: number = 4;
  static readonly PLACES_ARTICLES_REQUEST_LIMIT: number = 10;
  static readonly PLACES_SEARCH_RADIUS_METERS: number = 10000;
}
