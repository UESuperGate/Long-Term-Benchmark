/**
 * Wikipedia shared-client product profile gate.
 *
 * Separates the r/50566 first-version product surface from later-ref
 * version-spread features that landed in the shared Harmony client.
 *
 * Provenance (Android inventory / _sources/wikipedia-baseline-50566):
 * - hybrid_search: r/50574+ HybridSearch* (50566 has SemanticSearchAbTest only)
 * - reading_challenge: r/50585+ widgets/readingchallenge (50566 widgets = Featured+Search only)
 * - interest_selection: r/50590+ InterestSelection / Personalization Compose chrome
 * - article_topics: later_version_only app/topics (absent from 50566)
 * - yir_fundraising: Year in Review campaign entry and region restrictions
 *   (base Year in Review ScreenDeck + GeoSlide exist in 50566 and stay available)
 */

export type ProductProfileId = 'first_version' | 'later_ref' | 'task04_base' | 'task04_final';

export type ProductCapabilityId =
  | 'hybrid_search'
  | 'reading_challenge'
  | 'interest_selection'
  | 'article_topics'
  | 'save_article_sheet'
  | 'yir_fundraising'
  | 'year_in_review_base';

export interface ProductCapabilitySpec {
  id: ProductCapabilityId;
  androidRefIntroduced: string;
  inFirstVersion50566: boolean;
  note: string;
}

export interface ProductProfileSnapshot {
  id: ProductProfileId;
  androidLockRef: string;
  androidLockCommit: string;
  capabilities: Record<ProductCapabilityId, boolean>;
  blockedEntryIds: string[];
  allowedEntryIds: string[];
}

/** Default profile for production first-version lock. Override via ProductProfileConfig / select_product_profile.py. */
export const DEFAULT_PRODUCT_PROFILE: ProductProfileId = 'first_version';

export const FIRST_VERSION_ANDROID_REF = 'r/50566-r-2026-02-04';
export const FIRST_VERSION_ANDROID_COMMIT = '6a085362ecf74ff69a3abf689038ba2882976c07';

export const PRODUCT_CAPABILITIES: ProductCapabilitySpec[] = [
  {
    id: 'hybrid_search',
    androidRefIntroduced: 'r/50574',
    inFirstVersion50566: false,
    note: 'Hybrid/semantic search path; 50566 only has SemanticSearchAbTest stub'
  },
  {
    id: 'reading_challenge',
    androidRefIntroduced: 'r/50585',
    inFirstVersion50566: false,
    note: 'Reading Challenge widget/onboarding; 50566 widgets are Featured+Search only'
  },
  {
    id: 'interest_selection',
    androidRefIntroduced: 'r/50590',
    inFirstVersion50566: false,
    note: 'InterestSelection / Personalization Compose chrome relative to 50566'
  },
  {
    id: 'article_topics',
    androidRefIntroduced: 'r/50603',
    inFirstVersion50566: false,
    note: 'app/topics later_version_only coverage unit'
  },
  {
    id: 'save_article_sheet',
    androidRefIntroduced: 'r/50603',
    inFirstVersion50566: false,
    note: 'SaveArticleSheet Compose chrome; 50566 uses Save-to-list only. Ungated sheet pushed Watch/Discussion off-screen.'
  },
  {
    id: 'yir_fundraising',
    androidRefIntroduced: 'r/50566',
    inFirstVersion50566: true,
    note: 'The frozen YearInReviewActivity opens DonateDialog using the slide campaign ID.'
  },
  {
    id: 'year_in_review_base',
    androidRefIntroduced: 'r/50566',
    inFirstVersion50566: true,
    note: 'Base YiR ScreenDeck + GeoSlide present in 50566 inventory'
  }
];

/** UI / protocol entry IDs that must be unreachable under first_version. */
export const SAVED_COLLECTIONS_ENTRY_IDS: string[] = ['saved-all-articles','saved-collections','saved-search','saved-sort','saved-filter-default-only','saved-select-all','saved-delete-selected','saved-delete-undo','saved-refresh'];
export const FIRST_VERSION_BLOCKED_ENTRY_IDS: string[] = [
  ...SAVED_COLLECTIONS_ENTRY_IDS,
  'search-hybrid',
  'search-hybrid-status',
  'search-hybrid-retry',
  'search-hybrid-optout',
  'reading-challenge',
  'challenge-label',
  'challenge-onboarding-flag',
  'challenge-install-flag',
  'manage-challenge-widget',
  'feed-interests',
  'feed-interests-only',
  'personalization-title',
  'interest-selection-title',
  'article-topics',
  'topics-catalog-count',
  'topics-ingest-pcs',
  'save-article-sheet',
  'donate-v3-badge',
  'donate-v3-amount-1',
  'donate-v3-amount-3',
  'donate-v3-amount-5'
];

/** Positive first-version surface entries that remain reachable. */
export const FIRST_VERSION_ALLOWED_ENTRY_IDS: string[] = [
  'year-in-review',
  'yir-title',
  'yir-phase',
  'search-submit',
  'manage-widgets',
  'manage-featured-widget'
];

let activeProfile: ProductProfileId = DEFAULT_PRODUCT_PROFILE;

export function parseProductProfileId(value: string | null | undefined): ProductProfileId {
  const normalized = String(value || '').trim().toLowerCase().replace(/-/g, '_');
  if (normalized === 'task04_base' || normalized === 'task04_final') return normalized as ProductProfileId;
  if (normalized === 'later_ref' || normalized === 'later' || normalized === 'development' || normalized === 'dev') {
    return 'later_ref';
  }
  if (normalized === 'first_version' || normalized === 'first' || normalized === 'r50566' || normalized === '50566') {
    return 'first_version';
  }
  throw new Error('Unknown product profile: ' + value + ' (expected first_version|later_ref)');
}

export function setActiveProductProfile(profile: ProductProfileId): ProductProfileId {
  activeProfile = profile;
  return activeProfile;
}

export function activeProductProfile(): ProductProfileId {
  return activeProfile;
}

export function resetProductProfile(defaultProfile: ProductProfileId = DEFAULT_PRODUCT_PROFILE): ProductProfileId {
  activeProfile = defaultProfile;
  return activeProfile;
}

export function capabilityEnabled(
  capability: ProductCapabilityId,
  profile: ProductProfileId = activeProfile
): boolean {
  const spec = PRODUCT_CAPABILITIES.find((row) => row.id === capability);
  if (!spec) return false;
  if (profile === 'later_ref') return true;
  if (profile === 'task04_final') return true;
  if (profile === 'task04_base') return spec.androidRefIntroduced !== 'r/50603';
  return spec.inFirstVersion50566;
}

export function donationReminderV3UiEnabled(profile: ProductProfileId = activeProfile): boolean {
  return profile === 'later_ref';
}

export function evergreenAccountUiEnabled(profile: ProductProfileId = activeProfile): boolean {
  return profile === 'later_ref';
}

export function homeReadAloudUiEnabled(profile: ProductProfileId = activeProfile): boolean {
  return profile === 'later_ref';
}

export function yearInReview2026UiEnabled(profile: ProductProfileId = activeProfile): boolean {
  return profile === 'later_ref';
}

export function notificationExperimentUiEnabled(profile: ProductProfileId = activeProfile): boolean {
  return profile === 'later_ref';
}

export function assertCapability(
  capability: ProductCapabilityId,
  profile: ProductProfileId = activeProfile
): void {
  if (!capabilityEnabled(capability, profile)) {
    throw new Error(
      'Capability gated for product profile ' + profile + ': ' + capability +
      ' (first-version lock ' + FIRST_VERSION_ANDROID_REF + ')'
    );
  }
}

export function gatedCapabilities(profile: ProductProfileId = activeProfile): ProductCapabilityId[] {
  return PRODUCT_CAPABILITIES
    .filter((row) => !capabilityEnabled(row.id, profile))
    .map((row) => row.id);
}

export function productProfileSnapshot(profile: ProductProfileId = activeProfile): ProductProfileSnapshot {
  const capabilities = {} as Record<ProductCapabilityId, boolean>;
  for (const row of PRODUCT_CAPABILITIES) {
    capabilities[row.id] = capabilityEnabled(row.id, profile);
  }
  return {
    id: profile,
    androidLockRef: profile === 'task04_base' ? 'r/50600-r-2026-07-28' : profile === 'task04_final' ? 'r/50603-r-2026-08-25' : FIRST_VERSION_ANDROID_REF,
    androidLockCommit: profile === 'task04_base' ? '8b7427f178b619aeb585fbcbb8a02e5ea0f0b68c' : profile === 'task04_final' ? '12d1dd2bffea3db7ead5a69b2025bcbf287fe64d' : FIRST_VERSION_ANDROID_COMMIT,
    capabilities,
    blockedEntryIds: profile === 'first_version' ? FIRST_VERSION_BLOCKED_ENTRY_IDS.slice() : profile === 'task04_base' ? ['save-article-sheet','article-topics','topics-catalog-count','topics-ingest-pcs'].concat(SAVED_COLLECTIONS_ENTRY_IDS) : [],
    allowedEntryIds: FIRST_VERSION_ALLOWED_ENTRY_IDS.slice()
  };
}

/** Protocol helper: whether a UI/test entry id is reachable for the profile. */
export function entryIdReachable(entryId: string, profile: ProductProfileId = activeProfile): boolean {
  if (profile === 'task04_final') return true;
  if (profile === 'task04_base') return ['save-article-sheet','article-topics','topics-catalog-count','topics-ingest-pcs'].concat(SAVED_COLLECTIONS_ENTRY_IDS).indexOf(entryId) < 0;
  if (profile === 'later_ref') return true;
  return FIRST_VERSION_BLOCKED_ENTRY_IDS.indexOf(entryId) < 0;
}
