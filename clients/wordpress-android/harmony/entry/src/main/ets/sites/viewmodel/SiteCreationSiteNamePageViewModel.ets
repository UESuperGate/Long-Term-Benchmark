import { appPreferencesStore } from '../../persistence/AppPreferencesStore';

const DRAFT_SITE_NAME_KEY: string = 'site_creation_draft_site_name';
const DRAFT_SITE_INTENT_KEY: string = 'site_creation_draft_site_intent';

/**
 * Port of SiteCreationSiteNameViewModel. On Android it is activity scoped, so the host can own an
 * instance and pass it to the page to keep the typed name when the user navigates back to this step.
 */
@ObservedV2
export class SiteCreationSiteNamePageViewModel {
  @Trace siteName: string = '';
  @Trace siteIntentLabel: string = '';

  async hydrate(siteIntent?: string): Promise<void> {
    if (siteIntent !== undefined) {
      this.siteIntentLabel = siteIntent;
      await appPreferencesStore.setString(DRAFT_SITE_INTENT_KEY, siteIntent);
    } else {
      this.siteIntentLabel = await appPreferencesStore.getString(DRAFT_SITE_INTENT_KEY, '');
    }
    this.siteName = await appPreferencesStore.getString(DRAFT_SITE_NAME_KEY, '');
  }

  onSiteNameChanged(siteName: string): void {
    this.siteName = siteName;
    appPreferencesStore.setString(DRAFT_SITE_NAME_KEY, siteName).then(() => {});
  }

  isContinueButtonEnabled(): boolean {
    return this.siteName.trim().length > 0;
  }

  /** The raw input, untrimmed, or undefined when it is blank and must not be submitted. */
  enteredSiteName(): string | undefined {
    return this.isContinueButtonEnabled() ? this.siteName : undefined;
  }
}
