import { appPreferencesStore } from '../../persistence/AppPreferencesStore';
import { PREF_MAIN_PAGE_INDEX, PREF_SHOULD_HIDE_JETPACK_FEATURE_CARD,
  PREF_JETPACK_FEATURE_CARD_LAST_SHOWN } from '../../persistence/AppPreferenceKeys';
import { AccountSessionStore } from '../../persistence/AccountSessionStore';
import { SiteRecord } from '../../persistence/model/SiteRecord';
import { SelectedSiteRepository } from '../../sites/SelectedSiteRepository';
import { MainActionType } from '../model/MainBottomSheet/MainBottomSheetModels';
import { common } from '@kit.AbilityKit';
import { WordPressBootstrap } from '../../persistence/WordPressBootstrap';

const WP_MAIN_TAB: string = 'MySitePage';
const JETPACK_REMIND_MS: number = 4 * 24 * 60 * 60 * 1000;

export interface MainShellRouteParams {
  siteId: number;
  site?: SiteRecord;
}

export interface SiteCapabilityFlags {
  hasSite: boolean;
  canEditPages: boolean;
  isSelfHostedAdmin: boolean;
  experimentalPostTypes: boolean;
  canManageOptions: boolean;
  accessedViaWpComRest: boolean;
  canEditThemeOptions: boolean;
  hasApplicationPassword: boolean;
  selfHostedRest: boolean;
  showWpAdmin: boolean;
  showJetpackFeature: boolean;
}

/** WPMainActivity / WPMainNavigationView WordPress flavor behavior. */
@ObservedV2
export class WPMainShellViewModel {
  @Trace activeTab: string = WP_MAIN_TAB;
  @Trace showCreateSheet: boolean = false;
  @Trace selectedSite?: SiteRecord = undefined;
  @Trace accountName: string = '';
  @Trace accountAvatar: string = '';
  @Trace showJetpackFeatureCard: boolean = false;

  async initialize(context: common.Context): Promise<void> {
    await WordPressBootstrap.initialize(context);
    await SelectedSiteRepository.initSelectedSite();
    this.selectedSite = SelectedSiteRepository.getSelectedSite();
    await this.restoreMainTabIndex();
    this.accountName = await AccountSessionStore.getAccountUserName();
    await this.refreshJetpackFeatureCard();
  }

  private async restoreMainTabIndex(): Promise<void> {
    let index = await appPreferencesStore.getNumber(PREF_MAIN_PAGE_INDEX, 0);
    if (index > 0) {
      index = 0;
    }
    await appPreferencesStore.setNumber(PREF_MAIN_PAGE_INDEX, 0);
    this.activeTab = WP_MAIN_TAB;
  }

  canShowCreateFab(): boolean {
    return this.activeTab === WP_MAIN_TAB && this.selectedSite !== undefined;
  }

  hasFullSiteAccess(): boolean {
    const site = this.selectedSite;
    if (site === undefined) {
      return false;
    }
    if (!site.isWpCom && site.apiRestUsername.length > 0) {
      return true;
    }
    return site.isUsingWpComRestApi;
  }

  async onCreateAction(actionType: MainActionType): Promise<string | undefined> {
    const site = this.selectedSite;
    if (site === undefined) {
      return undefined;
    }
    if (actionType === MainActionType.CREATE_NEW_POST) {
      return 'GutenbergKitPage';
    }
    if (actionType === MainActionType.CREATE_NEW_PAGE) {
      return 'PagesPage';
    }
    return undefined;
  }

  createRouteParams(): MainShellRouteParams {
    const site = this.selectedSite;
    const params: MainShellRouteParams = { siteId: site?.localId ?? -1 };
    if (site !== undefined) {
      params.site = site;
    }
    return params;
  }

  async refreshJetpackFeatureCard(): Promise<void> {
    const hidden = await appPreferencesStore.getNumber(PREF_SHOULD_HIDE_JETPACK_FEATURE_CARD, 0) === 1;
    if (hidden) {
      this.showJetpackFeatureCard = false;
      return;
    }
    const lastShown = await appPreferencesStore.getNumber(PREF_JETPACK_FEATURE_CARD_LAST_SHOWN, 0);
    const now = Date.now();
    if (lastShown === 0 || now - lastShown >= JETPACK_REMIND_MS) {
      this.showJetpackFeatureCard = true;
      if (now - lastShown >= JETPACK_REMIND_MS && lastShown > 0) {
        await appPreferencesStore.setNumber(PREF_JETPACK_FEATURE_CARD_LAST_SHOWN, 0);
      }
    } else {
      this.showJetpackFeatureCard = false;
    }
  }

  async remindJetpackLater(): Promise<void> {
    await appPreferencesStore.setNumber(PREF_JETPACK_FEATURE_CARD_LAST_SHOWN, Date.now());
    this.showJetpackFeatureCard = false;
  }

  async hideJetpackCard(): Promise<void> {
    await appPreferencesStore.setNumber(PREF_SHOULD_HIDE_JETPACK_FEATURE_CARD, 1);
    this.showJetpackFeatureCard = false;
  }

  async refreshSiteOrAccount(): Promise<void> {
    if (SelectedSiteRepository.hasSelectedSite()) {
      await SelectedSiteRepository.refreshCurrentSite();
      this.selectedSite = SelectedSiteRepository.getSelectedSite();
    } else {
      this.accountName = await AccountSessionStore.getAccountUserName();
    }
  }

  siteCapabilityFlags(): SiteCapabilityFlags {
    const site = this.selectedSite;
    const hasSite = site !== undefined;
    const selfHosted = hasSite && !site!.isWpCom;
    const flags: SiteCapabilityFlags = {
      hasSite: hasSite,
      canEditPages: hasSite && (selfHosted || site!.isUsingWpComRestApi),
      isSelfHostedAdmin: selfHosted,
      experimentalPostTypes: false,
      canManageOptions: hasSite && !site!.isUsingWpComRestApi,
      accessedViaWpComRest: site?.isUsingWpComRestApi ?? true,
      canEditThemeOptions: selfHosted,
      hasApplicationPassword: selfHosted && site!.apiRestUsername.length > 0,
      selfHostedRest: selfHosted,
      showWpAdmin: selfHosted,
      showJetpackFeature: this.showJetpackFeatureCard
    };
    return flags;
  }
}