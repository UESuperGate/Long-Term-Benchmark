/*
 * ArkTS port of features/share/{api,impl} (Element X Android v26.10.1): ShareIntentData (plain text only),
 * ShareEntryPoint callback, ShareDataSender, ShareState, ShareResult, SharePresenter.
 */
import { MatrixClient, MatrixClientProvider, RoomId, SessionId } from '../matrix/MatrixApi';

/** Content received from another application. */
export class ShareIntentData {
  text: string;

  constructor(text: string) {
    this.text = text;
  }
}

export enum AsyncActionStatus {
  Uninitialized = 'uninitialized',
  Loading = 'loading',
  Success = 'success',
  Failure = 'failure'
}

export class AsyncAction<T> {
  status: AsyncActionStatus;
  data: T | null;
  error: Error | null;

  constructor(status: AsyncActionStatus, data: T | null = null, error: Error | null = null) {
    this.status = status;
    this.data = data;
    this.error = error;
  }
}

/** ShareEntryPoint.Callback */
export interface ShareCallback {
  /** Called when the data has been shared, with the session which has been used, which can be different from the current one. */
  onDone(sessionId: SessionId, roomIds: RoomId[]): void;

  /** Called when the user cancels the share. */
  onCancel(): void;

  /** Called when the user has selected an account whose session is not verified. It must be verified before sharing. */
  onSessionVerificationRequired(sessionId: SessionId): void;
}

/** The result of a successful share, with the session which has been used. */
export class ShareResult {
  sessionId: SessionId;
  roomIds: RoomId[];

  constructor(sessionId: SessionId, roomIds: RoomId[]) {
    this.sessionId = sessionId;
    this.roomIds = roomIds;
  }
}

export class ShareState {
  shareAction: AsyncAction<ShareResult>;

  constructor(shareAction: AsyncAction<ShareResult>) {
    this.shareAction = shareAction;
  }
}

/** Sends the shared data to rooms of any session. Returns null on success, otherwise the error. */
export class ShareDataSender {
  send(client: MatrixClient, shareIntentData: ShareIntentData, roomIds: RoomId[]): Error | null {
    let result = true;
    for (const roomId of roomIds) {
      if (client.sendText(roomId, shareIntentData.text) !== null) {
        result = false;
      }
    }
    return result ? null : new Error('Failed to handle incoming share intent');
  }
}

export class SharePresenter {
  private shareIntentData: ShareIntentData;
  private matrixClientProvider: MatrixClientProvider;
  private shareDataSender: ShareDataSender;
  private shareActionState: AsyncAction<ShareResult> = new AsyncAction<ShareResult>(AsyncActionStatus.Uninitialized);

  constructor(shareIntentData: ShareIntentData, matrixClientProvider: MatrixClientProvider, shareDataSender: ShareDataSender) {
    this.shareIntentData = shareIntentData;
    this.matrixClientProvider = matrixClientProvider;
    this.shareDataSender = shareDataSender;
  }

  get state(): ShareState {
    return new ShareState(this.shareActionState);
  }

  /** Share the data to the rooms with [roomIds], which belong to the session [sessionId]. It can be another session than the current one. */
  onRoomSelected(sessionId: SessionId, roomIds: RoomId[]): void {
    if (this.shareActionState.status === AsyncActionStatus.Loading) {
      return;
    }
    this.shareActionState = new AsyncAction<ShareResult>(AsyncActionStatus.Loading);
    const clientResult = this.matrixClientProvider.getOrRestore(sessionId);
    if (clientResult.client === null) {
      this.shareActionState = new AsyncAction<ShareResult>(AsyncActionStatus.Failure, null, clientResult.error);
      return;
    }
    const error = this.shareDataSender.send(clientResult.client, this.shareIntentData, roomIds);
    this.shareActionState = error === null
      ? new AsyncAction<ShareResult>(AsyncActionStatus.Success, new ShareResult(sessionId, roomIds))
      : new AsyncAction<ShareResult>(AsyncActionStatus.Failure, null, error);
  }

  clearError(): void {
    this.shareActionState = new AsyncAction<ShareResult>(AsyncActionStatus.Uninitialized);
  }
}
