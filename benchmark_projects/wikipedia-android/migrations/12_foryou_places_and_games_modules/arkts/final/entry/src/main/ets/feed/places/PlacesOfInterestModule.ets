import { HistoryEntry } from '../../history/HistoryEntry';
import { PlacesOfInterestCard } from '../model/Card';

export class PlacesOfInterestLocationPromptModule {
  static readonly TITLE: string = 'Stories from places you love';
  static readonly DESCRIPTION: string = 'Articles will appear based on your last viewed place. Visit the Places tab and select a location.';
  static readonly BUTTON_TEXT: string = 'Go to Places';
}

export class PlacesOfInterestArticlesModule {
  static footerText(card: PlacesOfInterestCard): string {
    return `${card.distance} • Based on your location in Places`;
  }

  static historyEntry(card: PlacesOfInterestCard): HistoryEntry {
    return new HistoryEntry(card.title, HistoryEntry.SOURCE_FEED_PLACES);
  }
}
