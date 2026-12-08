/*
 * ArkTS port of libraries/accountselect (Element X Android v26.11.0, PR #7967).
 */
import {
  MatrixClientProvider, MatrixUser, PermalinkData, PermalinkKind, SessionId, SessionStore
} from '../matrix/MatrixApi';
import { OtherAccount } from '../matrix/ui/OtherAccount';

const BUBBLE_ICON = '💬';

export function toPillText(permalinkData: PermalinkData): string | null {
  if (permalinkData.kind === PermalinkKind.RoomLink && permalinkData.roomIdOrAlias !== null) {
    if (permalinkData.eventId !== null || permalinkData.threadId !== null) {
      return `${BUBBLE_ICON} > ${permalinkData.roomIdOrAlias.identifier}`;
    }
    return permalinkData.roomIdOrAlias.identifier;
  }
  if (permalinkData.kind === PermalinkKind.UserLink) {
    return permalinkData.userId;
  }
  return null;
}

export class AccountSelectState {
  linkPillText: string | null;
  isRoomLink: boolean;
  currentAccount: MatrixUser | null;
  otherAccounts: OtherAccount[];
  isAccountListExpanded: boolean;
  switchError: string | null;

  constructor(
    linkPillText: string | null,
    isRoomLink: boolean,
    currentAccount: MatrixUser | null,
    otherAccounts: OtherAccount[],
    isAccountListExpanded: boolean,
    switchError: string | null = null
  ) {
    this.linkPillText = linkPillText;
    this.isRoomLink = isRoomLink;
    this.currentAccount = currentAccount;
    this.otherAccounts = otherAccounts;
    this.isAccountListExpanded = isAccountListExpanded;
    this.switchError = switchError;
  }
}

export class AccountSelectPresenter {
  private linkPillText: string | null;
  private isRoomLink: boolean;
  private currentSessionId: SessionId | null;
  private isAccountListExpanded: boolean = true;
  private switchError: string | null = null;
  private baseUsers: MatrixUser[];
  private matrixClientProvider: MatrixClientProvider;
  private observedClients: Set<SessionId> = new Set<SessionId>();
  state: AccountSelectState;

  constructor(
    permalinkData: PermalinkData,
    sessionStore: SessionStore,
    matrixClientProvider: MatrixClientProvider
  ) {
    this.linkPillText = toPillText(permalinkData);
    this.isRoomLink = permalinkData.kind === PermalinkKind.RoomLink;
    const latest = sessionStore.getLatestSession();
    this.currentSessionId = latest !== null ? latest.userId : null;
    this.baseUsers = sessionStore.getAllSessions().map((s) => s.toMatrixUser());
    this.matrixClientProvider = matrixClientProvider;
    this.state = this.computeState();
    for (let i = 0; i < this.baseUsers.length; i++) {
      const uid = this.baseUsers[i].userId;
      const client = this.matrixClientProvider.getOrNull(uid);
      if (client !== null && !this.observedClients.has(uid)) {
        this.observedClients.add(uid);
        client.addProfileListener(() => this.refresh());
      }
    }
  }

  refresh(): void {
    this.state = this.computeState();
  }

  toggleAccountListExpanded(): void {
    this.isAccountListExpanded = !this.isAccountListExpanded;
    this.refresh();
  }

  selectAccount(sessionId: SessionId): void {
    this.currentSessionId = sessionId;
    this.switchError = null;
    this.refresh();
  }

  setSwitchError(error: string | null): void {
    this.switchError = error;
    this.refresh();
  }

  private computeState(): AccountSelectState {
    const accounts: MatrixUser[] = [];
    for (let i = 0; i < this.baseUsers.length; i++) {
      const baseUser = this.baseUsers[i];
      const client = this.matrixClientProvider.getOrNull(baseUser.userId);
      if (client === null) {
        accounts.push(baseUser);
      } else {
        const profile = client.userProfile();
        accounts.push(baseUser.withStatus(profile.displayedStatus, profile.rawStatus));
      }
    }
    let currentAccount: MatrixUser | null = null;
    for (let i = 0; i < accounts.length; i++) {
      if (accounts[i].userId === this.currentSessionId) {
        currentAccount = accounts[i];
        break;
      }
    }
    if (currentAccount === null && accounts.length > 0) {
      currentAccount = accounts[0];
    }
    const otherAccounts: OtherAccount[] = [];
    for (let i = 0; i < accounts.length; i++) {
      const acc = accounts[i];
      if (currentAccount === null || acc.userId !== currentAccount.userId) {
        otherAccounts.push(new OtherAccount(acc, 0));
      }
    }
    return new AccountSelectState(
      this.linkPillText,
      this.isRoomLink,
      currentAccount,
      otherAccounts,
      this.isAccountListExpanded,
      this.switchError
    );
  }
}
