/*
 * Owner of the application root for ArkTS final (v26.11.0).
 */
import { common } from '@kit.AbilityKit';
import { LoggedInTargetKind, RootFlow, RootTarget, RootTargetKind } from '../appnav/RootFlow';
import { IntentResolver } from '../appnav/intent/IntentResolver';
import { DefaultPermalinkSessionResolver } from '../appnav/intent/PermalinkSessionResolver';
import {
  CurrentUserMembership, DisplayedStatus, MatrixUser, SessionData
} from '../matrix/MatrixApi';
import { DefaultPermalinkParser } from '../matrix/impl/DefaultPermalinkParser';
import { MatrixSessionCache, RustMatrixClientFactory } from '../matrix/impl/RustMatrixClientFactory';
import { OtherAccount } from '../matrix/ui/OtherAccount';
import { EffectLog, FixtureSdk, FixtureSessionStore } from './sdk/FixtureSdk';

function text(event: Record<string, Object>, key: string): string {
  const value = event[key];
  if (typeof value !== 'string') {
    throw new Error(`event field ${key} is missing`);
  }
  return value;
}

function optText(event: Record<string, Object>, key: string): string | null {
  const value = event[key];
  return typeof value === 'string' && value.length > 0 ? value : null;
}

function parseMembership(raw: string): CurrentUserMembership {
  if (raw === 'INVITED') {
    return CurrentUserMembership.INVITED;
  }
  if (raw === 'LEFT') {
    return CurrentUserMembership.LEFT;
  }
  return CurrentUserMembership.JOINED;
}

function statusJson(status: DisplayedStatus | null): Record<string, Object | null> | null {
  if (status === null) {
    return null;
  }
  const row: Record<string, Object | null> = {};
  row['type'] = status.type;
  row['emoji'] = status.emoji;
  row['text'] = status.text;
  return row;
}

function userJson(user: MatrixUser): Record<string, Object | null> {
  const row: Record<string, Object | null> = {};
  row['userId'] = user.userId;
  row['displayName'] = user.displayName;
  row['avatarUrl'] = user.avatarUrl;
  row['avatarThumbnail'] = user.avatarThumbnail;
  row['displayedStatus'] = statusJson(user.displayedStatus);
  return row;
}

function otherAccountJson(account: OtherAccount): Record<string, Object | null> {
  const row: Record<string, Object | null> = {};
  row['user'] = userJson(account.user);
  row['unreadCount'] = account.unreadCount;
  return row;
}

export class PermalinkRoutingOwner {
  private context: common.UIAbilityContext;
  private log: EffectLog = new EffectLog();
  private trace: string[] = [];
  private sdk: FixtureSdk | null = null;
  private sessionStore: FixtureSessionStore | null = null;
  private sessionCache: MatrixSessionCache | null = null;
  private rootFlow: RootFlow | null = null;

  constructor(context: common.UIAbilityContext) {
    this.context = context;
  }

  mount(given: Record<string, Object>): void {
    this.trace.push('PermalinkRoutingOwner.mount');
    const sdk = new FixtureSdk(given, this.log);
    const sessionStore = new FixtureSessionStore(given);
    const sessionCache = new MatrixSessionCache(sessionStore, new RustMatrixClientFactory(sdk, sessionStore));
    const intentResolver = new IntentResolver(new DefaultPermalinkParser());
    const resolver = new DefaultPermalinkSessionResolver(sessionCache);
    this.sdk = sdk;
    this.sessionStore = sessionStore;
    this.sessionCache = sessionCache;
    this.rootFlow = new RootFlow(sessionStore, sessionCache, intentResolver, resolver);
  }

  private root(): RootFlow {
    if (this.rootFlow === null) {
      throw new Error('the application root is not mounted');
    }
    return this.rootFlow;
  }

  async dispatch(event: Record<string, Object>): Promise<void> {
    const name = text(event, 'name');
    this.trace.push(`PermalinkRoutingOwner.${name}`);
    const root = this.root();
    const sdk = this.sdk as FixtureSdk;
    const store = this.sessionStore as FixtureSessionStore;
    const cache = this.sessionCache as MatrixSessionCache;
    switch (name) {
      case 'rootSequence': {
        const steps = event['steps'] as Object[];
        for (let i = 0; i < steps.length; i++) {
          await this.dispatch(steps[i] as Record<string, Object>);
        }
        break;
      }
      case 'appStarted':
        root.onAppStarted();
        break;
      case 'openPermalink':
        this.trace.push('RootFlow.handleIntent');
        root.handleIntent(text(event, 'url'));
        break;
      case 'accountSelectToggleExpanded':
        this.trace.push('AccountSelectPresenter.toggleAccountListExpanded');
        if (root.accountSelectPresenter !== null) {
          root.accountSelectPresenter.toggleAccountListExpanded();
        }
        break;
      case 'accountSelectSelectAccount':
        this.trace.push('AccountSelectPresenter.selectAccount');
        if (root.accountSelectPresenter !== null) {
          root.accountSelectPresenter.selectAccount(text(event, 'sessionId'));
        }
        break;
      case 'accountSelectConfirm':
        this.trace.push('RootFlow.onAccountSelectConfirm');
        root.onAccountSelectConfirm();
        break;
      case 'accountSelectDismiss':
        this.trace.push('RootFlow.onAccountSelectDismiss');
        root.onAccountSelectDismiss();
        break;
      case 'openAddAccount':
        root.navigateToAddAccount();
        break;
      case 'loginCompleted': {
        sdk.registerSession(event);
        const userId = text(event, 'userId');
        const displayName = optText(event, 'displayName');
        const avatarUrl = optText(event, 'avatarUrl');
        const avatarThumbnail = optText(event, 'avatarThumbnail');
        if (root.notLoggedInFlow !== null) {
          root.notLoggedInFlow.completeLogin(new SessionData(userId, displayName, avatarUrl, avatarThumbnail, 0, 0, true));
        }
        break;
      }
      case 'logoutSession': {
        const sid = text(event, 'sessionId');
        const res = cache.getOrRestore(sid);
        if (res.client !== null) {
          res.client.logout(true, false);
        } else {
          store.removeSession(sid);
        }
        break;
      }
      case 'roomMembershipChanged': {
        const sid = text(event, 'sessionId');
        const roomId = text(event, 'roomId');
        const membership = parseMembership(text(event, 'membership'));
        const rname = optText(event, 'name');
        sdk.updateRoomMembership(sid, roomId, membership, rname);
        break;
      }
      case 'sdkProfileChanged': {
        const sid = text(event, 'sessionId');
        const displayName = optText(event, 'displayName');
        const rawStatus = event['displayedStatus'];
        let status: DisplayedStatus | null = null;
        if (rawStatus !== undefined && rawStatus !== null) {
          const obj = rawStatus as Record<string, Object>;
          status = new DisplayedStatus(
            typeof obj['type'] === 'string' ? obj['type'] as string : 'UserSet',
            optText(obj, 'emoji'),
            optText(obj, 'text')
          );
        }
        sdk.updateProfile(sid, displayName, status);
        break;
      }
      case 'sessionRestoreStateChanged': {
        const sid = text(event, 'sessionId');
        const rawRestore = event['restoreFails'];
        const restoreFails = typeof rawRestore === 'boolean' ? rawRestore as boolean : null;
        sdk.setRestoreState(sid, restoreFails);
        const rawValid = event['isTokenValid'];
        if (typeof rawValid === 'boolean') {
          const existing = store.getSession(sid);
          if (existing !== null) {
            store.updateData(existing.withTokenValid(rawValid as boolean));
          }
        }
        break;
      }
      default:
        throw new Error(`Unsupported root event: ${name}`);
    }
  }

  snapshot(): Record<string, Object | null> {
    const root = this.root();
    const backstack: Record<string, Object | null>[] = [];
    for (const rootTarget of root.backstack) {
      if (rootTarget.kind === RootTargetKind.LoggedInFlow) {
        const loggedInRow: Record<string, Object | null> = {};
        loggedInRow['target'] = 'LoggedInFlow';
        loggedInRow['sessionId'] = rootTarget.sessionId;
        backstack.push(loggedInRow);
        const loggedIn = root.loggedInFlow;
        const children = loggedIn !== null ? loggedIn.backstack : [];
        for (const child of children) {
          if (child.kind === LoggedInTargetKind.Room && child.roomIdOrAlias !== null) {
            const roomRow: Record<string, Object | null> = {};
            roomRow['target'] = 'Room';
            roomRow['sessionId'] = rootTarget.sessionId;
            roomRow['roomIdOrAlias'] = child.roomIdOrAlias.identifier;
            roomRow['viaParameters'] = child.viaParameters.slice();
            roomRow['eventId'] = child.eventId;
            backstack.push(roomRow);
          } else if (child.kind === LoggedInTargetKind.Thread && child.roomIdOrAlias !== null) {
            const threadRow: Record<string, Object | null> = {};
            threadRow['target'] = 'Thread';
            threadRow['sessionId'] = rootTarget.sessionId;
            threadRow['roomIdOrAlias'] = child.roomIdOrAlias.identifier;
            threadRow['threadId'] = child.threadId;
            threadRow['eventId'] = child.eventId;
            backstack.push(threadRow);
          } else if (child.kind === LoggedInTargetKind.UserProfile) {
            const userRow: Record<string, Object | null> = {};
            userRow['target'] = 'UserProfile';
            userRow['sessionId'] = rootTarget.sessionId;
            userRow['userId'] = child.userId;
            backstack.push(userRow);
          }
        }
      } else if (rootTarget.kind === RootTargetKind.AccountSelect) {
        const asRow: Record<string, Object | null> = {};
        asRow['target'] = 'AccountSelect';
        asRow['sessionId'] = rootTarget.sessionId;
        backstack.push(asRow);
      } else if (rootTarget.kind === RootTargetKind.SignedOutFlow) {
        const soRow: Record<string, Object | null> = {};
        soRow['target'] = 'SignedOutFlow';
        soRow['sessionId'] = rootTarget.sessionId;
        backstack.push(soRow);
      } else {
        const row: Record<string, Object | null> = {};
        row['target'] = rootTarget.kind as string;
        backstack.push(row);
      }
    }

    let accountSelectJson: Record<string, Object | null> | null = null;
    const hasAccountSelect = root.backstack.some((t: RootTarget) => t.kind === RootTargetKind.AccountSelect);
    if (hasAccountSelect && root.accountSelectPresenter !== null) {
      const s = root.accountSelectPresenter.state;
      accountSelectJson = {};
      accountSelectJson['linkPillText'] = s.linkPillText;
      accountSelectJson['isRoomLink'] = s.isRoomLink;
      accountSelectJson['showRoomSubtitle'] = s.isRoomLink;
      accountSelectJson['currentAccount'] = s.currentAccount !== null ? userJson(s.currentAccount) : null;
      accountSelectJson['otherAccounts'] = s.otherAccounts.map((a: OtherAccount) => otherAccountJson(a));
      accountSelectJson['isAccountListExpanded'] = s.isAccountListExpanded;
      accountSelectJson['continueEnabled'] = s.currentAccount !== null;
      accountSelectJson['switchError'] = s.switchError;
    }

    const store = this.sessionStore as FixtureSessionStore;
    const sessionRows: Record<string, Object>[] = store.getAllSessions().map((s: SessionData) => {
      const row: Record<string, Object> = {};
      row['sessionId'] = s.userId;
      row['isTokenValid'] = s.isTokenValid;
      return row;
    });

    const result: Record<string, Object | null> = {};
    result['backstack'] = backstack;
    result['latestSessionId'] = store.latestSessionId;
    result['sessions'] = sessionRows;
    result['cachedSessionIds'] = (this.sessionCache as MatrixSessionCache).cachedSessionIds();
    result['accountSelect'] = accountSelectJson;
    return result;
  }

  effects(): Record<string, Object | null>[] {
    return JSON.parse(JSON.stringify(this.log.rows)) as Record<string, Object | null>[];
  }

  invokedMethods(): string[] {
    return this.trace.slice();
  }
}
