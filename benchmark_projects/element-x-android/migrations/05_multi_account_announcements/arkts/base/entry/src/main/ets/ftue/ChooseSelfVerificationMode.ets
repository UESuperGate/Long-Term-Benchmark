/*
 * ArkTS port of ChooseSelfVerificationModePresenter (Element X Android v26.09.4).
 */
import { DirectLogoutPresenter, DirectLogoutState } from '../logout/Logout';
import { MatrixClient } from '../matrix/MatrixApi';

export class ChooseSelfVerificationModeState {
  directLogoutState: DirectLogoutState;

  constructor(directLogoutState: DirectLogoutState) {
    this.directLogoutState = directLogoutState;
  }
}

export class ChooseSelfVerificationModePresenter {
  private directLogoutPresenter: DirectLogoutPresenter;
  state: ChooseSelfVerificationModeState;

  constructor(matrixClient: MatrixClient) {
    this.directLogoutPresenter = new DirectLogoutPresenter(matrixClient);
    this.state = new ChooseSelfVerificationModeState(this.directLogoutPresenter.state);
  }
}
