/*
 * ArkTS port of features/logout/impl/LogoutPresenter.kt (Element X Android v26.10.1, PR #7788).
 */
import { MatrixClient, MatrixUser } from '../matrix/MatrixApi';

export enum AsyncActionStatus {
  Uninitialized = 'Uninitialized',
  ConfirmingNoParams = 'ConfirmingNoParams',
  Loading = 'Loading',
  Success = 'Success',
  Failure = 'Failure'
}

export class LogoutState {
  currentUser: MatrixUser;
  isLastDevice: boolean;
  logoutAction: AsyncActionStatus;

  constructor(currentUser: MatrixUser, isLastDevice: boolean, logoutAction: AsyncActionStatus) {
    this.currentUser = currentUser;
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
    this.matrixClient.addProfileListener(() => {
      this.state = this.computeState();
    });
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
    return new LogoutState(this.matrixClient.userProfile(), this.matrixClient.isLastDevice(), this.logoutAction);
  }
}
