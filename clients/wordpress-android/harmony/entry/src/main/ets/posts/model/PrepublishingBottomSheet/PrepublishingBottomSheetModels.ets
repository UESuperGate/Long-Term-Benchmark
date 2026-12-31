import { PrepublishingHomePageParams } from '../PrepublishingHomePage/PrepublishingHomeModels';
import { PrepublishingAddCategoryParams } from '../PrepublishingAddCategoryPage/PrepublishingAddCategoryModels';
import { PrepublishingCategoriesParams } from '../PrepublishingCategoriesPage/PrepublishingCategoriesModels';
import { PrepublishingTagsParams } from '../PrepublishingTagsPage/PrepublishingTagsModels';
import { PrepublishingPublishSettingsParams } from '../PrepublishingPublishSettingsPage/PrepublishingPublishSettingsModels';

// PrepublishingViewModel.kt PrepublishingScreen enum
export enum PrepublishingScreen {
  HOME = 0,
  PUBLISH = 1,
  TAGS = 2,
  CATEGORIES = 3,
  ADD_CATEGORY = 4,
  SOCIAL = 5
}

/** Android SITE + IS_PAGE args (PrepublishingBottomSheetFragment.kt:338-349). */
export interface PrepublishingBottomSheetParams extends PrepublishingHomePageParams {
  siteId: number;
  isPage: boolean;
  hasPost: boolean;
  restoredScreen?: PrepublishingScreen;
  restoredCategoriesBundle?: PrepublishingCategoriesParams;
  restoredAddCategoryBundle?: PrepublishingAddCategoryParams;
}

export type PublishPost = boolean;

export interface PrepublishingHomePopResult {
  publishPost: PublishPost;
}

export type PrepublishingScreenRouteParams =
  | PrepublishingHomePageParams
  | PrepublishingPublishSettingsParams
  | PrepublishingTagsParams
  | PrepublishingCategoriesParams
  | PrepublishingAddCategoryParams
  | undefined;