/*
 * ArkTS port of ChooseSelfVerificationModePresenter (Element X Android v26.10.1, PR #7899).
 */
import { MatrixClient, MatrixUser } from '../matrix/MatrixApi';

export class ChooseSelfVerificationModeState {
  currentUser: MatrixUser;

  constructor(currentUser: MatrixUser) {
    this.currentUser = currentUser;
  }
}

export class ChooseSelfVerificationModePresenter {
  private matrixClient: MatrixClient;
  state: ChooseSelfVerificationModeState;

  constructor(matrixClient: MatrixClient) {
    this.matrixClient = matrixClient;
    this.state = new ChooseSelfVerificationModeState(matrixClient.userProfile());
    this.matrixClient.addProfileListener(() => {
      this.state = new ChooseSelfVerificationModeState(this.matrixClient.userProfile());
    });
  }
}
