import { PrepublishingHomePageParams } from '../model/PrepublishingHomePage/PrepublishingHomeModels';
import { PrepublishingAddCategoryParams } from '../model/PrepublishingAddCategoryPage/PrepublishingAddCategoryModels';
import { PrepublishingCategoriesParams } from '../model/PrepublishingCategoriesPage/PrepublishingCategoriesModels';
import { PrepublishingTagsParams } from '../model/PrepublishingTagsPage/PrepublishingTagsModels';
import { PrepublishingPublishSettingsParams } from '../model/PrepublishingPublishSettingsPage/PrepublishingPublishSettingsModels';
import {
  PrepublishingBottomSheetParams,
  PrepublishingHomePopResult,
  PrepublishingScreen,
  PrepublishingScreenRouteParams,
  PublishPost
} from '../model/PrepublishingBottomSheet/PrepublishingBottomSheetModels';

// PrepublishingViewModel.kt
@ObservedV2
export class PrepublishingBottomSheetViewModel {
  @Trace contentMinHeightRes: Resource = $r('app.float.prepublishing_fragment_container_min_height');
  @Trace sheetVisible: boolean = true;

  onDismissSheet: () => void = () => {};
  onSubmitButtonClicked: (publishPost: PublishPost) => void = () => {};
  onOpenBlogSharing: (siteId: number) => void = () => {};

  private sheetPathStack: NavPathStack | undefined = undefined;
  private params: PrepublishingBottomSheetParams | undefined = undefined;
  private currentScreen: PrepublishingScreen = PrepublishingScreen.HOME;
  private tagsFetched: boolean = false;
  private isStarted: boolean = false;

  bindPathStack(stack: NavPathStack): void {
    this.sheetPathStack = stack;
  }

  start(params: PrepublishingBottomSheetParams | undefined): void {
    if (this.isStarted) {
      return;
    }
    this.isStarted = true;
    this.params = params;

    if (params === undefined) {
      this.requestDismiss();
      return;
    }

    this.contentMinHeightRes = params.isPage
      ? $r('app.float.prepublishing_fragment_container_min_height_for_page')
      : $r('app.float.prepublishing_fragment_container_min_height');

    if (!params.hasPost) {
      // PrepublishingViewModel.kt:77-80
      console.error('PrepublishingBottomSheet: started without a post; dismissing.');
      this.requestDismiss();
      return;
    }

    this.currentScreen = params.restoredScreen ?? PrepublishingScreen.HOME;
    this.openInitialNavigation();
    this.fetchTagsOnce();
  }

  shouldShowSheet(): boolean {
    return this.params !== undefined && this.params.hasPost;
  }

  routeName(screen: PrepublishingScreen): string {
    switch (screen) {
      case PrepublishingScreen.HOME:
        return 'PrepublishingHomePage';
      case PrepublishingScreen.PUBLISH:
        return 'PrepublishingPublishSettingsPage';
      case PrepublishingScreen.TAGS:
        return 'PrepublishingTagsPage';
      case PrepublishingScreen.CATEGORIES:
        return 'PrepublishingCategoriesPage';
      case PrepublishingScreen.ADD_CATEGORY:
        return 'PrepublishingAddCategoryPage';
      case PrepublishingScreen.SOCIAL:
        return 'PrepublishingSocialPage';
      default:
        return 'PrepublishingHomePage';
    }
  }

  paramsForScreen(screen: PrepublishingScreen): PrepublishingScreenRouteParams {
    const siteId = this.params?.siteId ?? 0;
    switch (screen) {
      case PrepublishingScreen.HOME:
        return this.buildHomeParams();
      case PrepublishingScreen.PUBLISH:
        return {} as PrepublishingPublishSettingsParams;
      case PrepublishingScreen.TAGS:
        return { siteId: siteId } as PrepublishingTagsParams;
      case PrepublishingScreen.CATEGORIES:
        return this.params?.restoredCategoriesBundle ?? ({ site: siteId } as PrepublishingCategoriesParams);
      case PrepublishingScreen.ADD_CATEGORY:
        return this.params?.restoredAddCategoryBundle ?? ({
          site: siteId,
          selectedCategoryIds: []
        } as PrepublishingAddCategoryParams);
      case PrepublishingScreen.SOCIAL:
        return undefined;
      default:
        return this.buildHomeParams();
    }
  }

  buildHomeParams(): PrepublishingHomePageParams {
    const p = this.params ?? { siteId: 0, isPage: false, hasPost: true };
    return {
      siteId: p.siteId,
      siteName: p.siteName,
      siteIconUrl: p.siteIconUrl,
      postId: p.postId,
      isPage: p.isPage,
      isPrivatePost: p.isPrivatePost,
      tagsText: p.tagsText,
      categoriesText: p.categoriesText,
      publishDateLabel: p.publishDateLabel,
      featuredImageState: p.featuredImageState,
      featuredImageUri: p.featuredImageUri,
      featuredImageEditingSupported: p.featuredImageEditingSupported,
      footerButtonKind: p.footerButtonKind,
      jetpackSocialKind: p.jetpackSocialKind
    };
  }

  onHomePopResult(result: Object | undefined): void {
    if (result === undefined || result === null) {
      return;
    }
    const typed = result as PrepublishingHomePopResult;
    if (typed.publishPost !== undefined) {
      this.onSubmitButtonClicked(typed.publishPost);
      this.requestDismiss();
    }
  }

  // PrepublishingBottomSheetFragment.kt:116-122 + PrepublishingViewModel.onDeviceBackPressed
  handleSheetBackPressed(stackDepth: number): boolean {
    if (stackDepth > 1) {
      return false;
    }
    this.onDeviceBackPressed();
    return true;
  }

  onDeviceBackPressed(): void {
    if (this.currentScreen === PrepublishingScreen.CATEGORIES ||
      this.currentScreen === PrepublishingScreen.ADD_CATEGORY ||
      this.currentScreen === PrepublishingScreen.TAGS) {
      // Child NavDestination handles commit-then-pop via onBackPressed
      return;
    }
    this.onBackClicked();
  }

  onBackClicked(): void {
    if (this.currentScreen === PrepublishingScreen.ADD_CATEGORY) {
      this.currentScreen = PrepublishingScreen.CATEGORIES;
      this.replaceTopWithCurrentScreen();
      return;
    }
    if (this.currentScreen !== PrepublishingScreen.HOME) {
      this.currentScreen = PrepublishingScreen.HOME;
      this.popToHome();
      return;
    }
    this.requestDismiss();
  }

  navigateToSharingSettings(): void {
    const siteId = this.params?.siteId ?? 0;
    this.onOpenBlogSharing(siteId);
  }

  private openInitialNavigation(): void {
    const stack = this.sheetPathStack;
    if (stack === undefined) {
      return;
    }
    const target = this.currentScreen;
    stack.pushPathByName(this.routeName(PrepublishingScreen.HOME), this.buildHomeParams(),
      (popInfo: PopInfo) => {
        this.onHomePopResult(popInfo.result);
      });
    if (target !== PrepublishingScreen.HOME) {
      stack.pushPathByName(this.routeName(target), this.paramsForScreen(target));
    }
  }

  private replaceTopWithCurrentScreen(): void {
    const stack = this.sheetPathStack;
    if (stack === undefined) {
      return;
    }
    stack.pop();
    stack.pushPathByName(this.routeName(this.currentScreen), this.paramsForScreen(this.currentScreen));
  }

  private popToHome(): void {
    const stack = this.sheetPathStack;
    if (stack === undefined) {
      return;
    }
    while (stack.size() > 1) {
      stack.pop();
    }
  }

  private requestDismiss(): void {
    this.sheetVisible = false;
    this.onDismissSheet();
  }

  private fetchTagsOnce(): void {
    if (this.tagsFetched) {
      return;
    }
    this.tagsFetched = true;
    // TODO(data-layer): TaxonomyActionBuilder.newFetchTagsAction(site) — PrepublishingViewModel.kt:177-178
  }
}