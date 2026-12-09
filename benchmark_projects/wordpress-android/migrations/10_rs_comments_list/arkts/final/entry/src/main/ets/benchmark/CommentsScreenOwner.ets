/*
 * Owner of the site's Comments screen: the production entry point that picks the comments list implementation, wires it
 * to FluxC, wordpress-rs and the platform leaves, renders its state for pages/Index, and is the public observation
 * surface described in the integration contract.
 */
import { common } from '@kit.AbilityKit';
import { CommentEntity, CommentStatus, SiteModel, SnackbarAction, SnackbarMessage } from '../sdk/Sdk';
import {
  CommentFilter, ExperimentalFeature, ExperimentalFeatures, UnifiedCommentListViewModel
} from '../ui/comments/unified/UnifiedCommentListViewModel';
import { CommentsRsDataSource } from '../ui/comments/unified/CommentsRsDataSource';
import { CommentBrowsingSession, CommentsRsBatchAction, CommentsRsListTab, CommentsTabUiState, CommentRsUiModel } from '../ui/commentsrs/CommentsRsListUiState';
import { CommentsRsListViewModel, SelectionActionState } from '../ui/commentsrs/CommentsRsListViewModel';
import { EffectLog, FixtureServer } from './sdk/FixtureServer';

function text(event: Record<string, Object>, key: string): string {
  const value = event[key];
  if (typeof value !== 'string') {
    throw new Error(`event field ${key} is missing`);
  }
  return value;
}

function integer(event: Record<string, Object>, key: string, fallback: number | null = null): number {
  const value = event[key];
  if (typeof value === 'number') {
    return value;
  }
  if (fallback !== null) {
    return fallback;
  }
  throw new Error(`event field ${key} is missing`);
}

export function statusOf(action: string): CommentStatus {
  switch (action) {
    case 'APPROVE':
    case 'NOT_SPAM':
    case 'UNTRASH':
      return CommentStatus.APPROVED;
    case 'UNAPPROVE':
      return CommentStatus.UNAPPROVED;
    case 'SPAM':
      return CommentStatus.SPAM;
    case 'TRASH':
      return CommentStatus.TRASH;
    case 'DELETE':
      return CommentStatus.DELETED;
    default:
      throw new Error(`unknown batch action ${action}`);
  }
}

export class UiCommentRow {
  id: number;
  author: string;
  snippet: string;
  status: string;

  constructor(id: number, author: string, snippet: string, status: string) {
    this.id = id;
    this.author = author;
    this.snippet = snippet;
    this.status = status;
  }
}

export class UiSnackbar {
  message: string;
  actionLabel: string | null;

  constructor(message: string, actionLabel: string | null) {
    this.message = message;
    this.actionLabel = actionLabel;
  }
}

export class CommentsScreenOwner {
  private context: common.UIAbilityContext;
  private log: EffectLog = new EffectLog();
  private trace: string[] = [];
  private server: FixtureServer | null = null;
  private site: SiteModel = new SiteModel(1, 'https://example.blog');
  private experimentalFeatures: ExperimentalFeatures = new ExperimentalFeatures([]);
  private legacyList: UnifiedCommentListViewModel | null = null;
  private legacyTab: CommentFilter = CommentFilter.ALL;
  private rsList: CommentsRsListViewModel | null = null;
  private browsingSession: CommentBrowsingSession = new CommentBrowsingSession();
  private lastSnackbar: UiSnackbar | null = null;
  private lastSnackbarAction: SnackbarAction | null = null;

  constructor(context: common.UIAbilityContext) {
    this.context = context;
  }

  private showSnackbar(message: SnackbarMessage): void {
    this.lastSnackbar = new UiSnackbar(message.message, message.actionLabel);
    this.lastSnackbarAction = message.onAction;
    const row: Record<string, Object | null> = { 'name': 'snackbar', 'message': message.message, 'args': message.args, 'actionLabel': message.actionLabel };
    this.log.emit(row);
  }

  private openDetail(commentId: number): void {
    const row: Record<string, Object | null> = { 'name': 'openCommentDetail', 'commentId': commentId };
    this.log.emit(row);
  }

  mount(given: Record<string, Object>): void {
    this.trace.push('CommentsScreenOwner.mount');
    this.server = new FixtureServer(given, this.log);
    const siteJson = given['site'] !== undefined ? given['site'] as Record<string, Object> : {} as Record<string, Object>;
    this.site = new SiteModel(integer(siteJson, 'id', 1), typeof siteJson['url'] === 'string' ? siteJson['url'] as string : 'https://example.blog');
    this.experimentalFeatures = new ExperimentalFeatures(Array.isArray(given['experimentalFeatures']) ? given['experimentalFeatures'] as string[] : []);
    this.legacyList = null;
    this.legacyTab = CommentFilter.ALL;
    this.rsList = null;
    this.lastSnackbar = null;
    this.lastSnackbarAction = null;
  }

  private requireServer(): FixtureServer {
    if (this.server === null) {
      throw new Error('the comments screen is not mounted');
    }
    return this.server;
  }

  private legacy(): UnifiedCommentListViewModel {
    if (this.legacyList === null) {
      throw new Error('the legacy comments list is not displayed');
    }
    return this.legacyList;
  }

  private legacyComment(event: Record<string, Object>): CommentEntity | undefined {
    const id = integer(event, 'commentId');
    return this.legacy().uiState.comments.find((comment: CommentEntity) => comment.remoteCommentId === id);
  }

  private tabOf(event: Record<string, Object>): CommentsRsListTab {
    if (typeof event['tab'] === 'string') {
      return event['tab'] as CommentsRsListTab;
    }
    return this.rsList !== null && this.rsList.currentTab !== null ? this.rsList.currentTab : CommentsRsListTab.ALL;
  }

  /** The rs list handles the screen events when it is displayed (RS_UNIFIED_COMMENTS experimental feature). */
  private dispatchRs(list: CommentsRsListViewModel, name: string, event: Record<string, Object>): boolean {
    switch (name) {
      case 'selectTab': {
        const tab = this.tabOf(event);
        list.onTabChanged(tab);
        list.initTab(tab);
        return true;
      }
      case 'scrollToEnd':
        list.loadMore(this.tabOf(event));
        return true;
      case 'pullToRefresh':
        list.refreshTab(this.tabOf(event), true);
        return true;
      case 'openSearch':
        list.onSearchOpen();
        return true;
      case 'typeSearch':
        list.onSearchQueryChanged(text(event, 'query'));
        return true;
      case 'closeSearch':
        list.onSearchClose(this.tabOf(event));
        return true;
      case 'tapComment':
        list.onCommentClick(integer(event, 'commentId'));
        return true;
      case 'longPressComment':
        list.onCommentLongClick(integer(event, 'commentId'));
        return true;
      case 'clearSelection':
        list.onClearSelection();
        return true;
      case 'batchAction':
        list.onBatchAction(text(event, 'action') as CommentsRsBatchAction, this.tabOf(event));
        return true;
      case 'confirmPendingAction':
        list.onConfirmPendingAction(this.tabOf(event));
        return true;
      case 'dismissPendingAction':
        list.onDismissPendingAction();
        return true;
      default:
        return false;
    }
  }

  async dispatch(event: Record<string, Object>): Promise<void> {
    const name = text(event, 'name');
    this.trace.push(`CommentsScreenOwner.${name}`);
    const server = this.requireServer();
    if (this.rsList !== null && this.dispatchRs(this.rsList, name, event)) {
      return;
    }
    switch (name) {
      case 'openComments':
        if (this.experimentalFeatures.isEnabled(ExperimentalFeature.RS_UNIFIED_COMMENTS)) {
          const list = new CommentsRsListViewModel(this.site, new CommentsRsDataSource(server), server, server, this.browsingSession,
            (_site: SiteModel, id: number) => this.openDetail(id), (message: SnackbarMessage) => this.showSnackbar(message));
          this.rsList = list;
          list.onTabChanged(CommentsRsListTab.ALL);
          list.initTab(CommentsRsListTab.ALL);
        } else {
          this.legacyTab = CommentFilter.ALL;
          this.legacyList = new UnifiedCommentListViewModel(this.site, server, (message: SnackbarMessage) => this.showSnackbar(message),
            (id: number) => this.openDetail(id));
          this.legacyList.start(CommentFilter.ALL);
        }
        break;
      case 'selectTab': {
        const filter = text(event, 'tab') as CommentFilter;
        this.legacyTab = filter;
        this.legacy().start(filter);
        break;
      }
      case 'scrollToEnd':
        this.legacy().requestNextPage();
        break;
      case 'pullToRefresh':
        this.legacy().reload();
        break;
      case 'tapComment': {
        const comment = this.legacyComment(event);
        if (comment !== undefined) {
          this.legacy().onItemClick(comment);
        }
        break;
      }
      case 'longPressComment': {
        const comment = this.legacyComment(event);
        if (comment !== undefined) {
          this.legacy().onItemLongClick(comment);
        }
        break;
      }
      case 'clearSelection':
        this.legacy().clearActionModeSelection();
        break;
      case 'batchAction':
        this.legacy().performBatchModeration(statusOf(text(event, 'action')));
        break;
      case 'confirmPendingAction':
        this.legacy().onBatchModerationConfirmed();
        break;
      case 'dismissPendingAction':
        this.legacy().onBatchModerationConfirmationCanceled();
        break;
      case 'snackbarAction': {
        const action = this.lastSnackbarAction;
        this.lastSnackbar = null;
        this.lastSnackbarAction = null;
        if (action !== null) {
          action();
        }
        break;
      }
      case 'serverRespond':
        server.respond(integer(event, 'index', 0));
        break;
      case 'serverRespondAll':
        server.respondAll();
        break;
      case 'serverFailNextList':
        server.failNextList(typeof event['message'] === 'string' && (event['message'] as string).length > 0 ? event['message'] as string : null);
        break;
      case 'serverInsertComment':
        server.insertComment(event['comment'] as Record<string, Object>);
        break;
      case 'networkChanged':
        server.setNetwork(event['available'] === true);
        break;
      case 'clockAdvance':
        server.advance(integer(event, 'ms'));
        break;
      default:
        throw new Error(`Unsupported comments screen event: ${name}`);
    }
  }

  snapshot(): Record<string, Object | null> {
    const result: Record<string, Object | null> = {
      'screen': this.rsList !== null ? 'rs' : this.legacyList !== null ? 'legacy' : null
    };
    if (this.rsList !== null) {
      const list = this.rsList;
      const tabs: Record<string, Object> = {};
      list.tabStates.forEach((state: CommentsTabUiState, tab: CommentsRsListTab) => {
        const row: Record<string, Object | null> = {
          'commentIds': state.comments.map((comment: CommentRsUiModel) => comment.remoteCommentId),
          'isLoading': state.isLoading,
          'isRefreshing': state.isRefreshing,
          'isLoadingMore': state.isLoadingMore,
          'canLoadMore': state.canLoadMore,
          'error': state.error
        };
        tabs[tab as string] = row;
      });
      const currentTab = list.currentTab ?? CommentsRsListTab.ALL;
      let pending: Record<string, Object> | null = null;
      if (list.pendingConfirmation !== null) {
        pending = { 'action': list.pendingConfirmation.action as string, 'commentIds': list.pendingConfirmation.commentIds };
      }
      let session: Record<string, Object> | null = null;
      if (this.browsingSession.site !== null) {
        session = { 'commentIds': this.browsingSession.commentIds, 'hasNextPage': this.browsingSession.nextPageParams !== null };
      }
      const rs: Record<string, Object | null> = {
        'currentTab': currentTab as string,
        'tabs': tabs,
        'isSearchActive': list.isSearchActive,
        'searchQuery': list.searchQuery,
        'selectedIds': list.selectedIds.slice().sort((a: number, b: number) => a - b),
        'selectionActions': list.selectionActions(currentTab).map((item: SelectionActionState) => {
          const row: Record<string, Object> = { 'action': item.action as string, 'enabled': item.enabled };
          return row;
        }),
        'pendingConfirmation': pending,
        'browsingSession': session
      };
      result['rs'] = rs;
    }
    if (this.legacyList !== null) {
      const state = this.legacyList.uiState;
      const legacy: Record<string, Object | null> = {
        'commentIds': state.comments.map((comment: CommentEntity) => comment.remoteCommentId),
        'isLoading': state.isLoading,
        'hasMore': state.hasMore,
        'error': state.error,
        'selectedIds': state.selectedIds.slice().sort((a: number, b: number) => a - b),
        'pendingConfirmation': state.pendingModeration
      };
      result['legacy'] = legacy;
    }
    return result;
  }

  uiCurrentTab(): string {
    if (this.rsList !== null) {
      return (this.rsList.currentTab ?? CommentsRsListTab.ALL) as string;
    }
    return this.legacyTab as string;
  }

  uiVisibleComments(): UiCommentRow[] {
    if (this.rsList !== null) {
      const tab = this.rsList.currentTab ?? CommentsRsListTab.ALL;
      const state = this.rsList.tabStates.get(tab);
      if (state === undefined) {
        return [];
      }
      return state.comments.map((comment: CommentRsUiModel) =>
        new UiCommentRow(comment.remoteCommentId, comment.authorName, comment.snippet, comment.status as string));
    }
    if (this.legacyList !== null) {
      return this.legacyList.uiState.comments.map((comment: CommentEntity) =>
        new UiCommentRow(comment.remoteCommentId, comment.authorName, comment.content, comment.status as string));
    }
    return [];
  }

  uiSnackbar(): UiSnackbar | null {
    return this.lastSnackbar;
  }

  effects(): Record<string, Object | null>[] {
    return JSON.parse(JSON.stringify(this.log.rows)) as Record<string, Object | null>[];
  }

  invokedMethods(): string[] {
    return this.trace.slice();
  }
}
