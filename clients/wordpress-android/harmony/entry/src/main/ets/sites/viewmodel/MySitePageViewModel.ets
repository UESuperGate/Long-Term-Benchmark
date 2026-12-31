import { AccountSessionStore } from '../../persistence/AccountSessionStore';
import { isNetworkAvailable } from '../../connectivity/WpNetworkAvailability';
import { SelectedSiteRepository } from '../SelectedSiteRepository';
import { SiteRepository } from '../repository/SiteRepository';
import { SiteRecord } from '../../persistence/model/SiteRecord';
import { appPreferencesStore } from '../../persistence/AppPreferencesStore';

const JETPACK_DISMISS_KEY: string = 'mysite_jetpack_card_dismissed_until';

@ObservedV2
export class MySitePageViewModel {
  @Trace jetpackCardDismissed: boolean = false;
  @Trace hasSite: boolean = false;
  @Trace siteTitle: string = '';
  @Trace siteUrl: string = '';
  @Trace accountName: string = '';
  @Trace refreshing: boolean = false;

  async load(): Promise<void> {
    await SelectedSiteRepository.initSelectedSite();
    const site = SelectedSiteRepository.getSelectedSite();
    this.hasSite = site !== undefined;
    if (site !== undefined) {
      this.siteTitle = site.name;
      this.siteUrl = site.url;
    }
    this.accountName = await AccountSessionStore.getAccountUserName();
    const until = await appPreferencesStore.getNumber(JETPACK_DISMISS_KEY, 0);
    this.jetpackCardDismissed = until > Date.now();
  }

  async refresh(): Promise<void> {
    if (!isNetworkAvailable()) {
      return;
    }
    this.refreshing = true;
    if (AccountSessionStore.isSignedIn()) {
      await SiteRepository.fetchSitesList();
    }
    await SelectedSiteRepository.refreshCurrentSite();
    await this.load();
    this.refreshing = false;
  }

  remindLater(): void {
    const fourDaysMs = 4 * 24 * 60 * 60 * 1000;
    appPreferencesStore.setNumber(JETPACK_DISMISS_KEY, Date.now() + fourDaysMs).then(() => {});
    this.jetpackCardDismissed = true;
  }

  hideCard(): void {
    appPreferencesStore.setNumber(JETPACK_DISMISS_KEY, Number.MAX_SAFE_INTEGER).then(() => {});
    this.jetpackCardDismissed = true;
  }

  currentSite(): SiteRecord | undefined {
    return SelectedSiteRepository.getSelectedSite();
  }
}