/*
 * ArkTS port of NotLoggedInFlowNode.kt and ConfirmAccountProviderNode.kt (Element X Android v26.09.4).
 */
import { SessionData, SessionStore } from '../matrix/MatrixApi';

export type OnLoginDoneCallback = () => void;

export class NotLoggedInFlow {
  private sessionStore: SessionStore;
  private onDone: OnLoginDoneCallback;

  constructor(sessionStore: SessionStore, onDone: OnLoginDoneCallback) {
    this.sessionStore = sessionStore;
    this.onDone = onDone;
  }

  onConfirmAccountProviderBackClick(): void {
    // Not wired in v26.09.4
  }

  completeLogin(sessionData: SessionData): void {
    this.sessionStore.addSession(sessionData);
    this.onDone();
  }
}
