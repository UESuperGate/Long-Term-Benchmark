import { TaxonomyStore } from '../../../fluxc/store/TaxonomyStore';
import { SiteModel } from '../../../sdk/Sdk';

export enum PrepublishingScreen {
  HOME = 'HOME',
  PUBLISH = 'PUBLISH',
  TAGS = 'TAGS',
  CATEGORIES = 'CATEGORIES',
  ADD_CATEGORY = 'ADD_CATEGORY',
  CLOSED = 'CLOSED',
}

export class PrepublishingViewModel {
  private taxonomyStore: TaxonomyStore;
  private site: SiteModel | null = null;
  private tagsFetched: boolean = false;

  currentScreen: PrepublishingScreen | null = null;
  onTriggerDeviceBack: ((screen: PrepublishingScreen) => void) | null = null;
  onScreenChanged: ((screen: PrepublishingScreen) => void) | null = null;

  constructor(taxonomyStore: TaxonomyStore) {
    this.taxonomyStore = taxonomyStore;
  }

  start(site: SiteModel, initialScreen: PrepublishingScreen | null = null): void {
    this.site = site;
    const target = initialScreen !== null ? initialScreen : PrepublishingScreen.HOME;
    this.currentScreen = target;
    if (this.onScreenChanged !== null) {
      this.onScreenChanged(target);
    }
    if (!this.tagsFetched) {
      this.tagsFetched = true;
      this.taxonomyStore.fetchTags(site);
    }
  }

  navigateTo(screen: PrepublishingScreen): void {
    this.currentScreen = screen;
    if (this.onScreenChanged !== null) {
      this.onScreenChanged(screen);
    }
  }

  onDeviceBackPressed(): void {
    if (this.currentScreen === PrepublishingScreen.CATEGORIES ||
      this.currentScreen === PrepublishingScreen.ADD_CATEGORY ||
      this.currentScreen === PrepublishingScreen.TAGS) {
      if (this.onTriggerDeviceBack !== null) {
        this.onTriggerDeviceBack(this.currentScreen);
      }
    } else {
      this.onBackClicked();
    }
  }

  onBackClicked(): void {
    if (this.currentScreen === PrepublishingScreen.ADD_CATEGORY) {
      this.currentScreen = PrepublishingScreen.CATEGORIES;
    } else if (this.currentScreen !== PrepublishingScreen.HOME) {
      this.currentScreen = PrepublishingScreen.HOME;
    } else {
      this.currentScreen = PrepublishingScreen.CLOSED;
    }
    if (this.onScreenChanged !== null && this.currentScreen !== null) {
      this.onScreenChanged(this.currentScreen);
    }
  }

  onCloseClicked(): void {
    this.currentScreen = PrepublishingScreen.CLOSED;
    if (this.onScreenChanged !== null) {
      this.onScreenChanged(PrepublishingScreen.CLOSED);
    }
  }
}
