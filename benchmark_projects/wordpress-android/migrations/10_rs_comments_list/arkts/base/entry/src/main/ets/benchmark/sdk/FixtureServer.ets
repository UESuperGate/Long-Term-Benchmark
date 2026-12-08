/*
 * Fixture-backed leaves standing in for the WordPress REST API (reached through FluxC and wordpress-rs), the network
 * state and the main-thread clock. Production code only sees the interfaces from sdk/Sdk. Every request is appended to
 * the effect log when it is sent.
 */
import {
  Cancellable, CommentEntity, CommentListParams, CommentsPage, CommentsStore, CommentStatus, CommentWithViewContext,
  DelayedTask, DeleteCallback, FluxCResult, ListCallback, MainScheduler, ModerationCallback, NetworkUtilsWrapper,
  PageCallback, RsCommentStatus, SiteModel, UniffiWpApiClient, UpdateCallback, WpApiClientProvider, WpCommentsEndpoint,
  WpRequestResult
} from '../../sdk/Sdk';

export class EffectLog {
  rows: Record<string, Object | null>[] = [];

  emit(row: Record<string, Object | null>): void {
    this.rows.push(row);
  }
}

function str(value: Record<string, Object>, key: string, fallback: string = ''): string {
  const v = value[key];
  return typeof v === 'string' ? v : fallback;
}

function num(value: Record<string, Object>, key: string, fallback: number = 0): number {
  const v = value[key];
  return typeof v === 'number' ? v : fallback;
}

class ServerComment {
  id: number;
  author: string;
  content: string;
  status: string;
  postId: number;

  constructor(json: Record<string, Object>) {
    this.id = num(json, 'id');
    this.author = str(json, 'author');
    this.content = str(json, 'content');
    this.status = str(json, 'status');
    this.postId = num(json, 'postId');
  }
}

class PendingRequest implements Cancellable {
  deliver: DelayedTask;
  cancelled: boolean = false;

  constructor(deliver: DelayedTask) {
    this.deliver = deliver;
  }

  cancel(): void {
    this.cancelled = true;
  }
}

class Timer implements Cancellable {
  at: number;
  task: DelayedTask;
  cancelled: boolean = false;

  constructor(at: number, task: DelayedTask) {
    this.at = at;
    this.task = task;
  }

  cancel(): void {
    this.cancelled = true;
  }
}

function rsStatus(value: string): RsCommentStatus {
  switch (value) {
    case 'approved':
      return RsCommentStatus.APPROVED;
    case 'hold':
      return RsCommentStatus.HOLD;
    case 'spam':
      return RsCommentStatus.SPAM;
    case 'trash':
      return RsCommentStatus.TRASH;
    default:
      return RsCommentStatus.custom(value);
  }
}

function fluxStatus(value: string): CommentStatus {
  switch (value) {
    case 'approved':
      return CommentStatus.APPROVED;
    case 'hold':
      return CommentStatus.UNAPPROVED;
    case 'spam':
      return CommentStatus.SPAM;
    default:
      return CommentStatus.TRASH;
  }
}

class FixtureEndpoint implements WpCommentsEndpoint {
  private server: FixtureServer;

  constructor(server: FixtureServer) {
    this.server = server;
  }

  listWithViewContext(params: CommentListParams, callback: ListCallback): Cancellable {
    return this.server.list(params, callback);
  }

  update(commentId: number, status: RsCommentStatus, callback: UpdateCallback): Cancellable {
    return this.server.update(commentId, status, callback);
  }

  delete(commentId: number, callback: DeleteCallback): Cancellable {
    return this.server.deleteComment(commentId, callback);
  }
}

class FixtureClient implements UniffiWpApiClient {
  private endpoint: WpCommentsEndpoint;

  constructor(endpoint: WpCommentsEndpoint) {
    this.endpoint = endpoint;
  }

  comments(): WpCommentsEndpoint {
    return this.endpoint;
  }
}

export class FixtureServer implements WpApiClientProvider, CommentsStore, NetworkUtilsWrapper, MainScheduler {
  private log: EffectLog;
  private pageSize: number;
  private deferResponses: boolean;
  private failingCommentIds: number[];
  private comments: ServerComment[];
  private networkAvailable: boolean;
  private failNextListFlag: boolean = false;
  private failNextListMessage: string | null = null;
  private pending: PendingRequest[] = [];
  private now: number = 0;
  private timers: Timer[] = [];
  private client: FixtureClient;

  constructor(given: Record<string, Object>, log: EffectLog) {
    this.log = log;
    const config = given['server'] !== undefined ? given['server'] as Record<string, Object> : {} as Record<string, Object>;
    this.pageSize = num(config, 'pageSize', 30);
    this.deferResponses = config['deferResponses'] === true;
    this.failingCommentIds = Array.isArray(config['failingCommentIds']) ? config['failingCommentIds'] as number[] : [];
    const rows = Array.isArray(config['comments']) ? config['comments'] as Record<string, Object>[] : [];
    this.comments = rows.map((row: Record<string, Object>) => new ServerComment(row));
    this.networkAvailable = given['network'] !== false;
    this.client = new FixtureClient(new FixtureEndpoint(this));
  }

  private dispatch(deliver: DelayedTask): Cancellable {
    const request = new PendingRequest(deliver);
    if (this.deferResponses) {
      this.pending.push(request);
    } else {
      deliver();
    }
    return request;
  }

  /** The server answers the [index]-th (0 = oldest) request still waiting for a response. */
  respond(index: number): void {
    this.pending = this.pending.filter((request: PendingRequest) => !request.cancelled);
    if (index < 0 || index >= this.pending.length) {
      throw new Error(`no pending request #${index}`);
    }
    const request = this.pending.splice(index, 1)[0];
    request.deliver();
  }

  respondAll(): void {
    while (true) {
      this.pending = this.pending.filter((request: PendingRequest) => !request.cancelled);
      if (this.pending.length === 0) {
        return;
      }
      const request = this.pending.shift() as PendingRequest;
      request.deliver();
    }
  }

  failNextList(message: string | null): void {
    this.failNextListFlag = true;
    this.failNextListMessage = message;
  }

  insertComment(json: Record<string, Object>): void {
    this.comments.unshift(new ServerComment(json));
  }

  setNetwork(available: boolean): void {
    this.networkAvailable = available;
  }

  isNetworkAvailable(): boolean {
    return this.networkAvailable;
  }

  postDelayed(delayMs: number, task: DelayedTask): Cancellable {
    const timer = new Timer(this.now + delayMs, task);
    this.timers.push(timer);
    return timer;
  }

  advance(ms: number): void {
    const target = this.now + ms;
    while (true) {
      let next: Timer | null = null;
      for (const timer of this.timers) {
        if (!timer.cancelled && timer.at <= target && (next === null || timer.at < next.at)) {
          next = timer;
        }
      }
      if (next === null) {
        break;
      }
      const chosen = next;
      this.timers = this.timers.filter((timer: Timer) => timer !== chosen);
      this.now = chosen.at;
      chosen.task();
    }
    this.now = target;
    this.timers = this.timers.filter((timer: Timer) => !timer.cancelled);
  }

  private matchesStatus(comment: ServerComment, query: string | null): boolean {
    if (query === null || query === 'all') {
      return comment.status === 'approved' || comment.status === 'hold';
    }
    if (query === 'approve') {
      return comment.status === 'approved';
    }
    return comment.status === query;
  }

  private toView(comment: ServerComment): CommentWithViewContext {
    return new CommentWithViewContext(comment.id, comment.author, `https://gravatar.example/${comment.id}`,
      `<p>${comment.content}</p>`, `2026-10-0${(comment.id % 9) + 1}T10:00:00`, comment.postId, rsStatus(comment.status));
  }

  list(params: CommentListParams, callback: ListCallback): Cancellable {
    const row: Record<string, Object | null> = {
      'name': 'listComments', 'status': params.status !== null ? params.status.value : null, 'search': params.search, 'page': params.page
    };
    this.log.emit(row);
    const fail = this.failNextListFlag;
    const failMessage = this.failNextListMessage;
    this.failNextListFlag = false;
    return this.dispatch(() => {
      if (fail) {
        callback(new WpRequestResult<CommentWithViewContext[]>(false, null, null, failMessage));
        return;
      }
      const search = params.search;
      const matching = this.comments
        .filter((comment: ServerComment) => this.matchesStatus(comment, params.status !== null ? params.status.value : null))
        .filter((comment: ServerComment) => search === null || search.trim().length === 0 ||
          comment.author.toLowerCase().includes(search.toLowerCase()) || comment.content.toLowerCase().includes(search.toLowerCase()));
      const from = (params.page - 1) * this.pageSize;
      const page = matching.slice(from, from + this.pageSize).map((comment: ServerComment) => this.toView(comment));
      const next = from + this.pageSize < matching.length ? params.withPage(params.page + 1) : null;
      callback(new WpRequestResult<CommentWithViewContext[]>(true, page, next, null));
    });
  }

  update(commentId: number, status: RsCommentStatus, callback: UpdateCallback): Cancellable {
    const row: Record<string, Object | null> = { 'name': 'updateComment', 'commentId': commentId, 'status': status.value };
    this.log.emit(row);
    return this.dispatch(() => {
      const comment = this.comments.find((candidate: ServerComment) => candidate.id === commentId);
      if (comment === undefined || this.failingCommentIds.includes(commentId)) {
        callback(new WpRequestResult<CommentWithViewContext>(false, null, null, 'rest_cannot_edit'));
      } else {
        comment.status = status.value;
        callback(new WpRequestResult<CommentWithViewContext>(true, this.toView(comment), null, null));
      }
    });
  }

  deleteComment(commentId: number, callback: DeleteCallback): Cancellable {
    const row: Record<string, Object | null> = { 'name': 'deleteComment', 'commentId': commentId };
    this.log.emit(row);
    return this.dispatch(() => {
      const exists = this.comments.some((candidate: ServerComment) => candidate.id === commentId);
      if (!exists || this.failingCommentIds.includes(commentId)) {
        callback(new WpRequestResult<boolean>(false, null, null, 'rest_cannot_delete'));
      } else {
        this.comments = this.comments.filter((candidate: ServerComment) => candidate.id !== commentId);
        callback(new WpRequestResult<boolean>(true, true, null, null));
      }
    });
  }

  getWpApiClient(site: SiteModel): UniffiWpApiClient {
    return this.client;
  }

  fetchComments(site: SiteModel, statuses: CommentStatus[], offset: number, count: number, callback: PageCallback): Cancellable {
    const row: Record<string, Object | null> = { 'name': 'fluxcFetchComments', 'statuses': statuses.map((s: CommentStatus) => s as string), 'offset': offset };
    this.log.emit(row);
    return this.dispatch(() => {
      const matching = this.comments.filter((comment: ServerComment) => statuses.includes(fluxStatus(comment.status)));
      const page = matching.slice(offset, offset + count)
        .map((comment: ServerComment) => new CommentEntity(comment.id, comment.author, comment.content, fluxStatus(comment.status)));
      callback(new FluxCResult<CommentsPage>(new CommentsPage(page, offset + count < matching.length), null));
    });
  }

  moderateComment(site: SiteModel, remoteCommentId: number, newStatus: CommentStatus, callback: ModerationCallback): Cancellable {
    const row: Record<string, Object | null> = { 'name': 'fluxcModerateComment', 'commentId': remoteCommentId, 'status': newStatus as string };
    this.log.emit(row);
    return this.dispatch(() => {
      const comment = this.comments.find((candidate: ServerComment) => candidate.id === remoteCommentId);
      if (comment === undefined || this.failingCommentIds.includes(remoteCommentId)) {
        callback(new FluxCResult<boolean>(null, 'moderation failed'));
        return;
      }
      if (newStatus === CommentStatus.DELETED) {
        this.comments = this.comments.filter((candidate: ServerComment) => candidate !== comment);
      } else {
        comment.status = newStatus === CommentStatus.APPROVED ? 'approved' : newStatus === CommentStatus.UNAPPROVED ? 'hold' :
          newStatus === CommentStatus.SPAM ? 'spam' : 'trash';
      }
      callback(new FluxCResult<boolean>(true, null));
    });
  }
}
