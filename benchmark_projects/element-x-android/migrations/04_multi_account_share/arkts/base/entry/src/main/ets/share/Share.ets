/*
 * ArkTS port of features/share/{api,impl} (Element X Android v26.09.4): ShareIntentData (plain text only),
 * ShareEntryPoint callback, ShareState, ShareEvent, SharePresenter.
 */
import { MatrixClient, RoomId } from '../matrix/MatrixApi';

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
  onDone(roomIds: RoomId[]): void;
}

export class ShareState {
  shareAction: AsyncAction<RoomId[]>;

  constructor(shareAction: AsyncAction<RoomId[]>) {
    this.shareAction = shareAction;
  }
}

export class SharePresenter {
  private shareIntentData: ShareIntentData;
  private matrixClient: MatrixClient;
  private shareActionState: AsyncAction<RoomId[]> = new AsyncAction<RoomId[]>(AsyncActionStatus.Uninitialized);

  constructor(shareIntentData: ShareIntentData, matrixClient: MatrixClient) {
    this.shareIntentData = shareIntentData;
    this.matrixClient = matrixClient;
  }

  get state(): ShareState {
    return new ShareState(this.shareActionState);
  }

  onRoomSelected(roomIds: RoomId[]): void {
    this.shareActionState = new AsyncAction<RoomId[]>(AsyncActionStatus.Loading);
    let result = true;
    for (const roomId of roomIds) {
      if (this.matrixClient.sendText(roomId, this.shareIntentData.text) !== null) {
        result = false;
      }
    }
    this.shareActionState = result
      ? new AsyncAction<RoomId[]>(AsyncActionStatus.Success, roomIds)
      : new AsyncAction<RoomId[]>(AsyncActionStatus.Failure, null, new Error('Failed to handle incoming share intent'));
  }

  clearError(): void {
    this.shareActionState = new AsyncAction<RoomId[]>(AsyncActionStatus.Uninitialized);
  }
}
