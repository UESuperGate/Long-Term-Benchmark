/**
 * Active Wikipedia product profile selection.
 *
 * Edit PRODUCT_PROFILE_ID or run:
 *   python clients/wikipedia-android/select_product_profile.py first_version
 *   python clients/wikipedia-android/select_product_profile.py later_ref
 *
 * first_version (default): r/50566 surface; later-ref spread entries gated.
 * later_ref: keep hybrid / Reading Challenge / InterestSelection / topics / YiR fundraising for development.
 */
import { ProductProfileId, setActiveProductProfile } from './ProductProfile';

export const PRODUCT_PROFILE_ID: ProductProfileId = 'first_version';

/** Apply config at module load so Runtime / Index see the selected profile. */
export function applyProductProfileConfig(): ProductProfileId {
  return setActiveProductProfile(PRODUCT_PROFILE_ID);
}

applyProductProfileConfig();
