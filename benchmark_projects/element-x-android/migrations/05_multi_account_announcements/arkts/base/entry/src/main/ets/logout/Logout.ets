/*
 * ArkTS port of features/logout/impl (LogoutPresenter, DirectLogoutPresenter) from Element X Android v26.09.4.
 */
import { MatrixClient } from '../matrix/MatrixApi';

export enum AsyncActionStatus {
  Uninitialized = 'Uninitialized',
  ConfirmingNoParams = 'ConfirmingNoParams',
  Loading = 'Loading',
  Success = 'Success',
  Failure = 'Failure'
}

export class DirectLogoutState {
  canDoDirectSignOut: boolean;
  logoutAction: AsyncActionStatus;

  constructor(canDoDirectSignOut: boolean, logoutAction: AsyncActionStatus) {
    this.canDoDirectSignOut = canDoDirectSignOut;
    this.logoutAction = logoutAction;
  }
}

export class DirectLogoutPresenter {
  private matrixClient: MatrixClient;
  private logoutAction: AsyncActionStatus = AsyncActionStatus.Uninitialized;
  state: DirectLogoutState;

  constructor(matrixClient: MatrixClient) {
    this.matrixClient = matrixClient;
    this.state = this.computeState();
  }

  refresh(): void {
    this.state = this.computeState();
  }

  logout(ignoreSdkError: boolean): void {
    this.logoutAction = AsyncActionStatus.Loading;
    this.matrixClient.logout(true, ignoreSdkError);
    this.logoutAction = AsyncActionStatus.Success;
    this.refresh();
  }

  closeDialogs(): void {
    this.logoutAction = AsyncActionStatus.Uninitialized;
    this.refresh();
  }

  private computeState(): DirectLogoutState {
    return new DirectLogoutState(!this.matrixClient.isLastDevice() && this.matrixClient.isBackupUploadSteady(),
      this.logoutAction);
  }
}

export class LogoutState {
  isLastDevice: boolean;
  logoutAction: AsyncActionStatus;

  constructor(isLastDevice: boolean, logoutAction: AsyncActionStatus) {
    this.isLastDevice = isLastDevice;
    this.logoutAction = logoutAction;
  }
}

export class LogoutPresenter {
  private matrixClient: MatrixClient;
  private logoutAction: AsyncActionStatus = AsyncActionStatus.Uninitialized;
  state: LogoutState;

  constructor(matrixClient: MatrixClient) {
    this.matrixClient = matrixClient;
    this.state = this.computeState();
  }

  logout(ignoreSdkError: boolean): void {
    if (this.logoutAction === AsyncActionStatus.ConfirmingNoParams || ignoreSdkError) {
      this.logoutAction = AsyncActionStatus.Loading;
      this.matrixClient.logout(true, ignoreSdkError);
      this.logoutAction = AsyncActionStatus.Success;
    } else {
      this.logoutAction = AsyncActionStatus.ConfirmingNoParams;
    }
    this.state = this.computeState();
  }

  closeDialogs(): void {
    this.logoutAction = AsyncActionStatus.Uninitialized;
    this.state = this.computeState();
  }

  private computeState(): LogoutState {
    return new LogoutState(this.matrixClient.isLastDevice(), this.logoutAction);
  }
}
