/*
 * ArkTS port of features/login/NotLoggedInFlow.
 */
import { SessionData, SessionStore } from '../matrix/MatrixApi';

export type LoginDoneHandler = () => void;

export class NotLoggedInFlow {
  private sessionStore: SessionStore;
  private onDone: LoginDoneHandler;

  constructor(sessionStore: SessionStore, onDone: LoginDoneHandler) {
    this.sessionStore = sessionStore;
    this.onDone = onDone;
  }

  completeLogin(sessionData: SessionData): void {
    this.sessionStore.addSession(sessionData);
    this.onDone();
  }
}
