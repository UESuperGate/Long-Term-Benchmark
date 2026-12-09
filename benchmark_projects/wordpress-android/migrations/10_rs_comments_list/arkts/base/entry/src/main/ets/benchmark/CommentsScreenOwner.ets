/*
 * Owner of the site's Comments screen: the production entry point that picks the comments list implementation, wires it
 * to FluxC, wordpress-rs and the platform leaves, renders its state for pages/Index, and is the public observation
 * surface described in the integration contract.
 */
import { common } from '@kit.AbilityKit';
import { CommentEntity, CommentStatus, SiteModel, SnackbarAction, SnackbarMessage } from '../sdk/Sdk';
import { CommentFilter, ExperimentalFeatures, UnifiedCommentListViewModel } from '../ui/comments/unified/UnifiedCommentListViewModel';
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

  async dispatch(event: Record<string, Object>): Promise<void> {
    const name = text(event, 'name');
    this.trace.push(`CommentsScreenOwner.${name}`);
    const server = this.requireServer();
    switch (name) {
      case 'openComments':
        this.legacyTab = CommentFilter.ALL;
        this.legacyList = new UnifiedCommentListViewModel(this.site, server, (message: SnackbarMessage) => this.showSnackbar(message),
          (id: number) => this.openDetail(id));
        this.legacyList.start(CommentFilter.ALL);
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
    const result: Record<string, Object | null> = { 'screen': this.legacyList !== null ? 'legacy' : null };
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
    return this.legacyTab as string;
  }

  uiVisibleComments(): UiCommentRow[] {
    if (this.legacyList === null) {
      return [];
    }
    return this.legacyList.uiState.comments.map((comment: CommentEntity) =>
      new UiCommentRow(comment.remoteCommentId, comment.authorName, comment.content, comment.status as string));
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
