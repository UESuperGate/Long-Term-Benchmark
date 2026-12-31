import {
  FeaturedImageVisualState,
  JetpackSocialCardKind,
  PrepublishingFooterButtonModel,
  PrepublishingHomeActionModel,
  PrepublishingHomeHeaderModel,
  PrepublishingHomeListRow,
  PrepublishingHomePageParams,
  PrepublishingNavScreen,
  PrepublishingFeaturedImageModel,
  PrepublishingSocialModel,
  PrepublishingHomeRowKind,
  PrimaryFooterButtonKind,
  PublishPost
} from '../model/PrepublishingHomePage/PrepublishingHomeModels';

// PrepublishingHomeViewModel.kt, GetButtonUiStateUseCase.kt
@ObservedV2
export class PrepublishingHomePageViewModel {
  @Trace listRows: PrepublishingHomeListRow[] = [];
  @Trace footerButton: PrepublishingFooterButtonModel = {
    label: $r('app.string.prepublishing_nudges_home_publish_button'),
    publishPost: true
  };
  @Trace featuredMenuRetryMode: boolean = false;
  @Trace featuredMenuVisible: boolean = false;

  onNavigateScreen: (screen: PrepublishingNavScreen) => void = () => {};
  onSubmitFooter: (publishPost: PublishPost) => void = () => {};
  onLaunchFeaturedImagePicker: (postId: number) => void = () => {};
  onSyncFeaturedImageToEditor: () => void = () => {};
  onConnectSocialProfiles: () => void = () => {};
  onDismissSocialConnectPrompt: () => void = () => {};

  private isStarted: boolean = false;
  private params: PrepublishingHomePageParams = {};
  private postId: number = 1;
  private isPage: boolean = false;
  private isPrivatePost: boolean = false;
  private featuredImageState: FeaturedImageVisualState = FeaturedImageVisualState.IMAGE_EMPTY;
  private featuredImageUri: string = '';
  private featuredImageEditingSupported: boolean = true;
  private jetpackSocialKind: JetpackSocialCardKind = JetpackSocialCardKind.HIDDEN;

  start(params: PrepublishingHomePageParams | undefined): void {
    if (this.isStarted) {
      return;
    }
    this.isStarted = true;
    this.params = params ?? {};
    this.postId = this.params.postId ?? 1;
    this.isPage = this.params.isPage ?? false;
    this.isPrivatePost = this.params.isPrivatePost ?? false;
    this.featuredImageState = this.params.featuredImageState ?? FeaturedImageVisualState.IMAGE_EMPTY;
    this.featuredImageUri = this.params.featuredImageUri ?? '';
    this.featuredImageEditingSupported = this.params.featuredImageEditingSupported ?? true;
    this.jetpackSocialKind = this.params.jetpackSocialKind ?? JetpackSocialCardKind.HIDDEN;
  }

  refreshFeaturedImage(): void {
    // TODO(data-layer): recompute from FeaturedImageHelper.createCurrentFeaturedImageState
    this.rebuildListRows();
  }

  updateJetpackSocialKind(kind: JetpackSocialCardKind): void {
    this.jetpackSocialKind = kind;
    this.rebuildListRows();
  }

  onAppear(): void {
    this.rebuildListRows();
    this.applyFooterButton(this.params.footerButtonKind ?? PrimaryFooterButtonKind.PUBLISH);
  }

  onHomeActionTap(navScreen: PrepublishingNavScreen): void {
    this.onNavigateScreen(navScreen);
  }

  onSocialCardTap(): void {
    this.onNavigateScreen(PrepublishingNavScreen.SOCIAL);
  }

  onFooterButtonTap(): void {
    this.onSubmitFooter(this.footerButton.publishPost);
  }

  onFeaturedImageCardTap(): void {
    if (this.featuredImageState === FeaturedImageVisualState.IMAGE_EMPTY) {
      this.onFeaturedImageSetOrReplace();
      return;
    }
    if (this.featuredImageState === FeaturedImageVisualState.IMAGE_UPLOAD_FAILED) {
      this.featuredMenuRetryMode = true;
      this.featuredMenuVisible = true;
      return;
    }
    this.featuredMenuRetryMode = false;
    this.featuredMenuVisible = true;
  }

  onFeaturedMenuReplace(): void {
    this.featuredMenuVisible = false;
    this.onFeaturedImageSetOrReplace();
  }

  onFeaturedMenuRetry(): void {
    this.featuredMenuVisible = false;
    // TODO(data-layer): featuredImageHelper.retryFeaturedImageUpload
    this.featuredImageState = FeaturedImageVisualState.IMAGE_UPLOAD_IN_PROGRESS;
    this.rebuildListRows();
  }

  onFeaturedMenuRemove(): void {
    this.featuredMenuVisible = false;
    // TODO(data-layer): updateFeaturedImageUseCase NO_FEATURED_IMAGE_ID
    this.featuredImageState = FeaturedImageVisualState.IMAGE_EMPTY;
    this.featuredImageUri = '';
    this.onSyncFeaturedImageToEditor();
    this.rebuildListRows();
  }

  onFeaturedMenuDismiss(): void {
    this.featuredMenuVisible = false;
  }

  onConnectProfilesClick(): void {
    this.onConnectSocialProfiles();
  }

  onSocialNotNowClick(): void {
    this.onDismissSocialConnectPrompt();
    this.jetpackSocialKind = JetpackSocialCardKind.HIDDEN;
    this.rebuildListRows();
  }

  private onFeaturedImageSetOrReplace(): void {
    // TODO(data-layer): cancel in-flight featured upload before opening picker
    this.onLaunchFeaturedImagePicker(this.postId);
  }

  private applyFooterButton(kind: PrimaryFooterButtonKind): void {
    if (kind === PrimaryFooterButtonKind.SCHEDULE) {
      this.footerButton = {
        label: $r('app.string.prepublishing_nudges_home_schedule_button'),
        publishPost: false
      };
      return;
    }
    if (kind === PrimaryFooterButtonKind.UPDATE) {
      this.footerButton = {
        label: $r('app.string.prepublishing_nudges_home_update_button'),
        publishPost: false
      };
      return;
    }
    if (kind === PrimaryFooterButtonKind.SUBMIT_FOR_REVIEW) {
      this.footerButton = {
        label: $r('app.string.prepublishing_nudges_home_submit_button'),
        publishPost: true
      };
      return;
    }
    if (kind === PrimaryFooterButtonKind.SAVE) {
      this.footerButton = {
        label: $r('app.string.prepublishing_nudges_home_save_button'),
        publishPost: false
      };
      return;
    }
    this.footerButton = {
      label: $r('app.string.prepublishing_nudges_home_publish_button'),
      publishPost: true
    };
  }

  private rebuildListRows(): void {
    const rows: PrepublishingHomeListRow[] = [];
  const siteName: string = this.params.siteName ?? 'Example Site'; // TODO(data-layer): SiteModel.name
  const siteIconUrl: string = this.params.siteIconUrl ??
    'https://s0.wp.com/i/webclip/mipmap-2x.png'; // TODO(data-layer): SiteModel.iconUrl
  const header: PrepublishingHomeHeaderModel = {
    rowKind: PrepublishingHomeRowKind.HEADER,
    rowId: 'header',
    siteName: siteName,
    siteIconUrl: siteIconUrl
  };
  rows.push(header);

  const publishLabel: string = this.params.publishDateLabel ?? 'Publish immediately'; // TODO(data-layer): PostSettingsUtils
  const publishRow: PrepublishingHomeActionModel = {
    rowKind: PrepublishingHomeRowKind.HOME_ACTION,
    rowId: 'action-publish',
    actionTitle: $r('app.string.prepublishing_nudges_publish_action'),
    actionResult: publishLabel,
    actionTypeEnabledColor: !this.isPrivatePost,
    actionResultEnabledColor: !this.isPrivatePost,
    clickable: !this.isPrivatePost,
    navScreen: PrepublishingNavScreen.PUBLISH
  };
  rows.push(publishRow);

  if (!this.isPage) {
    const tagsValue: string = this.params.tagsText ?? '';
    const tagsResult: ResourceStr = tagsValue.length > 0 ?
      tagsValue : $r('app.string.prepublishing_nudges_home_tags_not_set');
    const tagsRow: PrepublishingHomeActionModel = {
      rowKind: PrepublishingHomeRowKind.HOME_ACTION,
      rowId: 'action-tags',
      actionTitle: $r('app.string.prepublishing_nudges_tags_action'),
      actionResult: tagsResult,
      actionTypeEnabledColor: true,
      actionResultEnabledColor: true,
      clickable: true,
      navScreen: PrepublishingNavScreen.TAGS
    };
    rows.push(tagsRow);

    const categoriesValue: string = this.params.categoriesText ?? '';
    const categoriesResult: ResourceStr = categoriesValue.length > 0 ?
      categoriesValue : $r('app.string.prepublishing_nudges_home_categories_not_set');
    const categoriesRow: PrepublishingHomeActionModel = {
      rowKind: PrepublishingHomeRowKind.HOME_ACTION,
      rowId: 'action-categories',
      actionTitle: $r('app.string.prepublishing_nudges_categories_action'),
      actionResult: categoriesResult,
      actionTypeEnabledColor: true,
      actionResultEnabledColor: true,
      clickable: true,
      navScreen: PrepublishingNavScreen.CATEGORIES
    };
    rows.push(categoriesRow);
  }

  if (!this.isPage && this.featuredImageEditingSupported) {
    const featured: PrepublishingFeaturedImageModel = {
      rowKind: PrepublishingHomeRowKind.FEATURED_IMAGE,
      rowId: 'featured-image',
      visualState: this.featuredImageState,
      mediaUri: this.featuredImageUri
    };
    rows.push(featured);
  }

  if (this.jetpackSocialKind !== JetpackSocialCardKind.HIDDEN) {
    const social: PrepublishingSocialModel = {
      rowKind: PrepublishingHomeRowKind.SOCIAL,
      rowId: 'social',
      cardKind: this.jetpackSocialKind,
      loaded: {
        title: 'Jetpack Social', // TODO(data-layer): PostSocialSharingModel.title
        description: 'Share to 3 social networks', // TODO(data-layer)
        isLowOnShares: false,
        iconCount: 3
      },
      showBottomDivider: this.jetpackSocialKind !== JetpackSocialCardKind.NO_CONNECTIONS
    };
    rows.push(social);
  }

    this.listRows = rows;
  }
}