/*
 * ArkTS port of libraries/accountselect (Element X Android v26.10.1, before PR #7967).
 */
import { MatrixUser, SessionStore } from '../matrix/MatrixApi';

export class AccountSelectState {
  accounts: MatrixUser[];

  constructor(accounts: MatrixUser[]) {
    this.accounts = accounts;
  }
}

export class AccountSelectPresenter {
  private sessionStore: SessionStore;

  constructor(sessionStore: SessionStore) {
    this.sessionStore = sessionStore;
  }

  get state(): AccountSelectState {
    return new AccountSelectState(this.sessionStore.getAllSessions().map((s) => s.toMatrixUser()));
  }
}
