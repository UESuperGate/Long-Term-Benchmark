/*
 * Owner of the site's Posts screen (WordPress Android 27.7 final): picks between the legacy FluxC list
 * and the redesigned PostRsListViewModel using WpRsRouting.canUseWpRs(site), wires it to the platform
 * leaves, and exposes the benchmark observation surface.
 */
import { common } from '@kit.AbilityKit';
import {
  AuthorFilterSelection, CauseOfOnPostChanged, OnPostChanged, OnPostUploaded, PostModel, SiteModel,
  SnackbarAction, SnackbarMessage
} from '../sdk/Sdk';
import { LegacyPostListType, PostsListViewModel } from '../ui/posts/PostsListViewModel';
import { PostRsListTab } from '../ui/postsrs/PostRsListTab';
import {
  isPostHeroFor, PostRsListEvent, PostRsMenuAction, PostRsUiModel, postToContentListRowUiState
} from '../ui/postsrs/PostRsModels';
import { PostRsListViewModel } from '../ui/postsrs/PostRsListViewModel';
import { ContentListQuickAction } from '../ui/rs/contentlist/ContentList';
import { RsSiteRestClient } from '../ui/rs/data/RsSiteRestClient';
import { RsFluxCBridge, RsPostChangeListener } from '../ui/rs/RsBridges';
import { RsReveal, RsTabUiState, WpRsRouting } from '../ui/rs/RsCore';
import { RsCommentCountFetcher } from '../ui/rs/RsMetricsAndMedia';
import { EffectLog, FixtureServer } from './sdk/FixtureServer';

function textVal(event: Record<string, Object>, key: string): string {
  const v = event[key];
  if (typeof v !== 'string') {
    throw new Error(`event field ${key} is missing`);
  }
  return v;
}

function intVal(event: Record<string, Object>, key: string, fallback: number | null = null): number {
  const v = event[key];
  if (typeof v === 'number') {
    return v;
  }
  if (fallback !== null) {
    return fallback;
  }
  throw new Error(`event field ${key} is missing`);
}

function optStr(obj: Record<string, Object>, key: string): string | null {
  const v = obj[key];
  return typeof v === 'string' && v.length > 0 ? v : null;
}

function numList(raw: Object | undefined): number[] {
  if (!Array.isArray(raw)) {
    return [];
  }
  const arr = raw as Object[];
  const out: number[] = [];
  for (let i = 0; i < arr.length; i++) {
    if (typeof arr[i] === 'number') {
      out.push(arr[i] as number);
    }
  }
  return out;
}

export class PostsScreenOwner {
  private context: common.UIAbilityContext;
  private log: EffectLog = new EffectLog();
  private trace: string[] = [];
  private server: FixtureServer | null = null;
  private wpRsRouting: WpRsRouting | null = null;
  private site: SiteModel | null = null;
  private legacyList: PostsListViewModel | null = null;
  private rsList: PostRsListViewModel | null = null;
  private revealRequests: RsReveal<PostRsListTab>[] = [];
  private lastSnackbarMessage: string | null = null;
  private lastSnackbarActionLabel: string | null = null;
  private lastSnackbarAction: SnackbarAction | null = null;

  constructor(context: common.UIAbilityContext) {
    this.context = context;
  }

  private showSnackbar(message: SnackbarMessage): void {
    this.lastSnackbarMessage = message.message;
    this.lastSnackbarActionLabel = message.actionLabel;
    this.lastSnackbarAction = message.onAction;
    const row: Record<string, Object | null> = {};
    row['name'] = 'snackbar';
    row['message'] = message.message;
    row['actionLabel'] = message.actionLabel;
    this.log.emit(row);
  }

  private handleEvent(event: PostRsListEvent): void {
    const row: Record<string, Object | null> = {};
    switch (event.kind) {
      case 'EditPost':
        row['name'] = 'editPost';
        row['postId'] = event.post !== null ? event.post.remotePostId : 0;
        row['isNewDraft'] = event.post !== null ? event.post.isLocallyChanged : false;
        break;
      case 'CreatePost':
        row['name'] = 'createPost';
        row['siteId'] = event.site !== null ? event.site.siteId : 0;
        break;
      case 'ViewPost':
        row['name'] = 'viewPost';
        row['url'] = event.url;
        break;
      case 'ReadPost':
        row['name'] = 'readPost';
        row['blogId'] = event.blogId;
        row['postId'] = event.postId;
        break;
      case 'SharePost':
        row['name'] = 'sharePost';
        row['url'] = event.url;
        row['title'] = event.title;
        break;
      case 'PromoteWithBlaze':
        row['name'] = 'promoteWithBlaze';
        row['postId'] = event.post !== null ? event.post.remotePostId : 0;
        break;
      case 'ViewStats':
        row['name'] = 'viewStats';
        row['siteId'] = event.site !== null ? event.site.siteId : 0;
        row['postId'] = event.postId;
        break;
      case 'ViewComments':
        row['name'] = 'viewComments';
        row['blogId'] = event.blogId;
        row['postId'] = event.postId;
        break;
      case 'OpenPostSettings':
        row['name'] = 'openPostSettings';
        row['postId'] = event.postId;
        break;
      case 'ShowToast':
        row['name'] = 'showToast';
        row['message'] = event.messageKey;
        break;
      case 'Finish':
        row['name'] = 'finish';
        break;
      default:
        return;
    }
    this.log.emit(row);
  }

  mount(given: Record<string, Object>): void {
    this.trace.push('PostsScreenOwner.mount');
    const server = new FixtureServer(given, this.log);
    this.server = server;
    this.wpRsRouting = new WpRsRouting(server);
    if (given['site'] !== undefined && given['site'] !== null) {
      this.site = this.parseSite(given['site'] as Record<string, Object>);
    } else {
      this.site = new SiteModel();
    }
  }

  private parseSite(json: Record<string, Object>): SiteModel {
    const originStr = typeof json['origin'] === 'string' ? json['origin'] as string : 'APP_PASSWORD';
    const origin = originStr === 'WPCOM_REST' ? SiteModel.ORIGIN_WPCOM_REST :
      originStr === 'XMLRPC' ? SiteModel.ORIGIN_XMLRPC : SiteModel.ORIGIN_APP_PASSWORD;
    const isSingleUser: boolean | null = typeof json['isSingleUserSite'] === 'boolean' ? json['isSingleUserSite'] as boolean : null;
    return new SiteModel(
      intVal(json, 'id', 1),
      intVal(json, 'siteId', 1),
      typeof json['url'] === 'string' ? json['url'] as string : 'https://example.blog',
      json['isWpCom'] === true,
      json['isJetpackConnected'] === true,
      origin,
      optStr(json, 'apiRestUsername'),
      optStr(json, 'apiRestPassword'),
      isSingleUser,
      json['hasCapabilityEditOthersPosts'] !== false,
      json['hasCapabilityPublishPosts'] !== false,
      json['hasCapabilityViewStats'] === true,
      json['isPhotonCapable'] === true
    );
  }

  private requireServer(): FixtureServer {
    if (this.server === null) {
      throw new Error('the posts screen is not mounted');
    }
    return this.server;
  }

  private tabOf(event: Record<string, Object>): PostRsListTab {
    return typeof event['tab'] === 'string' ? event['tab'] as PostRsListTab : PostRsListTab.PUBLISHED;
  }

  private dispatchRs(list: PostRsListViewModel, name: string, event: Record<string, Object>): boolean {
    switch (name) {
      case 'selectTab': {
        const tab = this.tabOf(event);
        list.onTabChanged(tab);
        list.initTab(tab);
        return true;
      }
      case 'scrollToEnd':
        list.loadMorePosts(this.tabOf(event));
        return true;
      case 'pullToRefresh':
        list.refreshTab(this.tabOf(event), true);
        return true;
      case 'settingsSaved':
        list.refreshAllTabs();
        return true;
      case 'openSearch':
        list.onSearchOpen();
        return true;
      case 'typeSearch':
        list.onSearchQueryChanged(textVal(event, 'query'), this.tabOf(event));
        return true;
      case 'closeSearch':
        list.onSearchClose(this.tabOf(event));
        return true;
      case 'selectAuthorFilter':
        list.onAuthorFilterChanged(textVal(event, 'selection') as AuthorFilterSelection, this.tabOf(event));
        return true;
      case 'toggleDensity':
        list.onDensityToggled(this.tabOf(event));
        return true;
      case 'rowsVisible':
        list.onRowsVisible(this.tabOf(event), numList(event['postIds']));
        return true;
      case 'openPost':
        list.openPost(intVal(event, 'postId'), this.tabOf(event));
        return true;
      case 'cancelOpeningPost':
        list.cancelOpeningPost();
        return true;
      case 'postMenuAction':
        list.onPostMenuAction(intVal(event, 'postId'), PostRsMenuAction.valueOf(textVal(event, 'action')));
        return true;
      case 'confirmPendingAction':
        list.onConfirmPendingAction();
        return true;
      case 'dismissPendingAction':
        list.onDismissPendingAction();
        return true;
      case 'createNewPost':
        list.createNewPost();
        return true;
      case 'screenVisible':
        list.onScreenVisible();
        return true;
      case 'screenHidden':
        list.onScreenHidden();
        return true;
      default:
        return false;
    }
  }

  async dispatch(event: Record<string, Object>): Promise<void> {
    const name = textVal(event, 'name');
    if (name === 'postsSequence') {
      const steps = event['steps'] as Object[];
      for (let i = 0; i < steps.length; i++) {
        await this.dispatch(steps[i] as Record<string, Object>);
      }
      return;
    }
    this.trace.push(`PostsScreenOwner.${name}`);
    const server = this.requireServer();
    if (this.rsList !== null && this.dispatchRs(this.rsList, name, event)) {
      return;
    }
    switch (name) {
      case 'openPosts':
        if (this.wpRsRouting !== null && this.wpRsRouting.canUseWpRs(this.site)) {
          const vm = new PostRsListViewModel(
            this.site,
            server,
            new RsSiteRestClient(server, server),
            server,
            new RsFluxCBridge(server, server, server),
            server,
            server,
            server,
            server,
            server,
            new RsPostChangeListener(server, server, server),
            server,
            new RsCommentCountFetcher(server),
            (ev: PostRsListEvent) => this.handleEvent(ev),
            (msg: SnackbarMessage) => this.showSnackbar(msg),
            (reveal: RsReveal<PostRsListTab>) => {
              this.revealRequests.push(reveal);
            }
          );
          this.rsList = vm;
          vm.initTab(PostRsListTab.PUBLISHED);
        } else if (this.site !== null) {
          const legacy = new PostsListViewModel(this.site, server);
          this.legacyList = legacy;
          legacy.start(LegacyPostListType.PUBLISHED);
        }
        break;
      case 'selectTab':
        if (this.legacyList !== null) {
          this.legacyList.start(this.tabOf(event) as string as LegacyPostListType);
        }
        break;
      case 'scrollToEnd':
        if (this.legacyList !== null) {
          this.legacyList.requestNextPage();
        }
        break;
      case 'pullToRefresh':
        if (this.legacyList !== null) {
          this.legacyList.reload();
        }
        break;
      case 'toggleDensity':
      case 'rowsVisible':
      case 'cancelOpeningPost':
      case 'screenVisible':
      case 'screenHidden':
      case 'settingsSaved':
        break;
      case 'fluxcPostChanged': {
        const localPostId = intVal(event, 'localPostId', 1);
        const localSiteId = intVal(event, 'localSiteId', this.site !== null ? this.site.id : 1);
        const isPage = event['isPage'] === true;
        const isError = event['isError'] === true;
        const isLocalUpdate = event['isLocalUpdate'] === true;
        const causeName = typeof event['cause'] === 'string' ? event['cause'] as string : CauseOfOnPostChanged.KIND_UPDATE;
        if (server.getPostByLocalPostId(localPostId) === null) {
          const m = new PostModel();
          m.localPostId = localPostId;
          m.localSiteId = localSiteId;
          m.isPage = isPage;
          server.insertOrUpdatePost(m, true);
        }
        const cause = new CauseOfOnPostChanged(causeName, localPostId, isLocalUpdate);
        server.emitOnPostChanged(new OnPostChanged(cause, isError));
        break;
      }
      case 'fluxcPostUploaded': {
        const remotePostId = intVal(event, 'remotePostId');
        const localSiteId = intVal(event, 'localSiteId', this.site !== null ? this.site.id : 1);
        const isPage = event['isPage'] === true;
        const status = typeof event['status'] === 'string' ? event['status'] as string : 'publish';
        const isError = event['isError'] === true;
        const model = new PostModel();
        model.localSiteId = localSiteId;
        model.remotePostId = remotePostId;
        model.status = status;
        model.isPage = isPage;
        server.emitOnPostUploaded(new OnPostUploaded(model, isError));
        break;
      }
      case 'snackbarAction': {
        const action = this.lastSnackbarAction;
        this.lastSnackbarMessage = null;
        this.lastSnackbarActionLabel = null;
        this.lastSnackbarAction = null;
        if (action !== null) {
          action();
        }
        break;
      }
      case 'serverRespond':
        server.respond(intVal(event, 'index', 0));
        break;
      case 'serverRespondAll':
        server.respondAll();
        break;
      case 'serverFailNextList':
        server.failNextList(optStr(event, 'message'), optStr(event, 'reason'), optStr(event, 'errorCode'));
        break;
      case 'serverInsertPost':
        server.insertPost(event['post'] as Record<string, Object>);
        break;
      case 'networkChanged':
        server.setNetwork(event['available'] === true);
        break;
      case 'clockAdvance':
        server.advance(intVal(event, 'ms'));
        break;
      default:
        throw new Error(`Unsupported posts screen event: ${name}`);
    }
  }

  snapshot(): Record<string, Object | null> {
    const server = this.requireServer();
    const result: Record<string, Object | null> = {};
    result['screen'] = this.rsList !== null ? 'rs' : this.legacyList !== null ? 'legacy' : null;
    const prefs: Record<string, Object | null> = {};
    prefs['postListAuthorSelection'] = server.getPostListAuthorSelection() as string;
    prefs['isContentListCondensed'] = server.getIsContentListCondensed();
    result['preferences'] = prefs;

    if (this.rsList !== null) {
      const list = this.rsList;
      const tabs: Record<string, Object> = {};
      list.tabStates.forEach((state: RsTabUiState<PostRsUiModel>, tab: PostRsListTab) => {
        const showDateGroups = list.showDateGroupsFor(tab);
        const itemsArr: Record<string, Object | null>[] = [];
        for (let i = 0; i < state.items.length; i++) {
          const post = state.items[i];
          const rowUi = postToContentListRowUiState(post);
          const rowActions = list.rowActionsFor(post);
          const item: Record<string, Object | null> = {};
          item['remoteId'] = rowUi.id;
          item['title'] = rowUi.title;
          item['excerpt'] = rowUi.excerpt;
          item['date'] = rowUi.dateLabel;
          item['authorId'] = post.authorId;
          item['authorDisplayName'] = rowUi.authorName;
          item['featuredImageId'] = post.featuredImageId;
          item['thumbnailUrl'] = rowUi.thumbnailImageUrl;
          item['heroUrl'] = rowUi.heroImageUrl;
          item['isFeaturedImageUnresolvable'] = post.isFeaturedImageUnresolvable;
          item['isHero'] = isPostHeroFor(post, showDateGroups, list.density);
          item['viewCount'] = rowUi.viewCount;
          item['commentCount'] = rowUi.commentCount;
          item['areMetricsPending'] = rowUi.areMetricsPending;
          item['badges'] = rowUi.badges;
          item['statusLabel'] = post.statusLabelKey;
          item['quickActions'] = rowActions.quickActions.map((q: ContentListQuickAction) => q.type as string);
          item['menuActions'] = rowActions.menuActions.map((a: PostRsMenuAction) => a.getName());
          itemsArr.push(item);
        }
        const tabRow: Record<string, Object | null> = {};
        tabRow['isLoading'] = state.isLoading;
        tabRow['isRefreshing'] = state.isRefreshing;
        tabRow['isLoadingMore'] = state.isLoadingMore;
        tabRow['canLoadMore'] = state.canLoadMore;
        tabRow['error'] = state.error;
        tabRow['isAuthError'] = state.isAuthError;
        tabRow['items'] = itemsArr;
        tabs[tab as string] = tabRow;
      });
      let pending: Record<string, Object> | null = null;
      if (list.pendingConfirmation !== null) {
        pending = {};
        pending['type'] = list.pendingConfirmation.type;
        pending['postId'] = list.pendingConfirmation.postId;
      }
      const revealsArr: Record<string, Object>[] = [];
      for (let i = 0; i < this.revealRequests.length; i++) {
        const r = this.revealRequests[i];
        const row: Record<string, Object> = {};
        row['tab'] = r.tab as string;
        row['remoteId'] = r.remoteId;
        revealsArr.push(row);
      }
      const rs: Record<string, Object | null> = {};
      rs['density'] = list.density as string;
      rs['authorFilter'] = list.authorFilter as string;
      rs['isAuthorFilterSupported'] = list.isAuthorFilterSupported;
      rs['isSearchActive'] = list.isSearchActive;
      rs['searchQuery'] = list.searchQuery;
      rs['isOpeningPost'] = list.isOpeningPost;
      rs['pendingConfirmation'] = pending;
      rs['revealRequests'] = revealsArr;
      rs['tabs'] = tabs;
      result['rs'] = rs;
    }
    if (this.legacyList !== null) {
      const state = this.legacyList.uiState;
      const legacy: Record<string, Object | null> = {};
      legacy['postIds'] = state.posts.map((p) => p.remotePostId);
      legacy['isLoading'] = state.isLoading;
      legacy['hasMore'] = state.hasMore;
      legacy['error'] = state.error;
      result['legacy'] = legacy;
    }
    if (this.lastSnackbarMessage !== null) {
      const sb: Record<string, Object | null> = {};
      sb['message'] = this.lastSnackbarMessage;
      sb['actionLabel'] = this.lastSnackbarActionLabel;
      result['lastSnackbar'] = sb;
    } else {
      result['lastSnackbar'] = null;
    }
    return result;
  }

  effects(): Record<string, Object | null>[] {
    return this.log.rows;
  }

  invokedMethods(): string[] {
    return this.trace;
  }
}
