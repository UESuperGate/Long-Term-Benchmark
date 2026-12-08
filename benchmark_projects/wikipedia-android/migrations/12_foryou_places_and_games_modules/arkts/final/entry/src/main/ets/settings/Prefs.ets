import { HomePreferenceType } from '../feed/personalization/homepreference/HomePreferenceType';
import { Cancellable, PrefsIo } from '../sdk/Sdk';
import { WikipediaApp } from '../WikipediaApp';

export class SavedLocationAndZoom {
  readonly latitude: number;
  readonly longitude: number;
  readonly zoom: number;

  constructor(latitude: number, longitude: number, zoom: number) {
    this.latitude = latitude;
    this.longitude = longitude;
    this.zoom = zoom;
  }
}

export type LocationListener = (location: SavedLocationAndZoom | null) => void;

export class PreferenceKeys {
  static readonly HOME_LANGUAGE_CODE: string = 'homeLanguageCode';
  static readonly HOME_PREFERENCE_SELECTION: string = 'homePreferenceSelection';
  static readonly PLACES_LAST_LOCATION_AND_ZOOM: string = 'placesLastLocation';
  static readonly HIDDEN_CARDS_LEGACY: string = 'legacyHiddenCards';
  static readonly OTD_GAME_QUESTIONS_PER_DAY: string = 'otdGameQuestionsPerDay';
}

export class Prefs {
  private static io(): PrefsIo {
    return WikipediaApp.getInstance().prefsIo;
  }

  static getHomeLanguageCode(): string {
    const fallback = WikipediaApp.getInstance().languageState.appLanguageCode;
    return Prefs.io().getString(PreferenceKeys.HOME_LANGUAGE_CODE, fallback) ?? fallback;
  }

  static setHomeLanguageCode(value: string): void {
    Prefs.io().setString(PreferenceKeys.HOME_LANGUAGE_CODE, value);
  }

  static getHomePreferenceSelection(): HomePreferenceType {
    const raw = Prefs.io().getString(PreferenceKeys.HOME_PREFERENCE_SELECTION, HomePreferenceType.PERSONALIZED);
    return raw === HomePreferenceType.COMMUNITY ? HomePreferenceType.COMMUNITY : HomePreferenceType.PERSONALIZED;
  }

  static setHomePreferenceSelection(value: HomePreferenceType): void {
    Prefs.io().setString(PreferenceKeys.HOME_PREFERENCE_SELECTION, value);
  }

  static getHiddenCards(): string[] {
    const raw = Prefs.io().getString(PreferenceKeys.HIDDEN_CARDS_LEGACY, null);
    if (raw === null) {
      return [];
    }
    try {
      const parsed = JSON.parse(raw) as Object[];
      if (!Array.isArray(parsed)) {
        return [];
      }
      const out: string[] = [];
      for (let i = 0; i < parsed.length; i++) {
        if (typeof parsed[i] === 'string') {
          out.push(parsed[i] as string);
        }
      }
      return out;
    } catch (_err) {
      return [];
    }
  }

  static setHiddenCards(value: string[]): void {
    Prefs.io().setString(PreferenceKeys.HIDDEN_CARDS_LEGACY, JSON.stringify(value));
  }

  static getPlacesLastLocationAndZoomLevel(): SavedLocationAndZoom | null {
    const raw = Prefs.io().getString(PreferenceKeys.PLACES_LAST_LOCATION_AND_ZOOM, null);
    if (raw === null) {
      return null;
    }
    try {
      const obj = JSON.parse(raw) as Record<string, Object>;
      const lat = obj['latitude'];
      const lon = obj['longitude'];
      if (typeof lat !== 'number' || typeof lon !== 'number') {
        return null;
      }
      const zoomVal = obj['zoom'];
      const zoom = typeof zoomVal === 'number' ? zoomVal : 13.0;
      return new SavedLocationAndZoom(lat, lon, zoom);
    } catch (_err) {
      return null;
    }
  }

  static setPlacesLastLocationAndZoomLevel(value: SavedLocationAndZoom | null): void {
    if (value === null) {
      Prefs.io().setString(PreferenceKeys.PLACES_LAST_LOCATION_AND_ZOOM, null);
      return;
    }
    const obj: Record<string, Object> = {
      'latitude': value.latitude,
      'longitude': value.longitude,
      'zoom': value.zoom
    };
    Prefs.io().setString(PreferenceKeys.PLACES_LAST_LOCATION_AND_ZOOM, JSON.stringify(obj));
  }

  static observePlacesLastLocation(listener: LocationListener): Cancellable {
    let last = Prefs.getPlacesLastLocationAndZoomLevel();
    listener(last);
    return Prefs.io().observeKeys([PreferenceKeys.PLACES_LAST_LOCATION_AND_ZOOM], () => {
      const current = Prefs.getPlacesLastLocationAndZoomLevel();
      const sameCoords = (last === null && current === null) ||
        (last !== null && current !== null && last.latitude === current.latitude && last.longitude === current.longitude);
      if (!sameCoords) {
        last = current;
        listener(current);
      }
    });
  }

  static getOtdGameQuestionsPerDay(): number {
    return Prefs.io().getInt(PreferenceKeys.OTD_GAME_QUESTIONS_PER_DAY, 5);
  }

  static setOtdGameQuestionsPerDay(value: number): void {
    Prefs.io().setInt(PreferenceKeys.OTD_GAME_QUESTIONS_PER_DAY, value);
  }
}
