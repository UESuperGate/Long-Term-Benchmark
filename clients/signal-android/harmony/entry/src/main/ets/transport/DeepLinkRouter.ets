import { ProtectedRouteEvaluator, ProtectedRouteState } from '../security/ProtectedRouteEvaluator';
import { KeyCacheLock } from '../security/KeyCacheLock';

export interface DeepLinkDispatch {
  route: string;
  param?: object;
  clearStack?: boolean;
}

export class DeepLinkRouter {
  static dispatch(uri: string): DeepLinkDispatch {
    const guard = ProtectedRouteEvaluator.evaluate({ currentPageName: 'DeepLinkEntryPage' });
    if (guard !== ProtectedRouteState.NORMAL) {
      return DeepLinkRouter.guardRoute(guard);
    }
  if (uri === undefined || uri.length === 0) {
      return { route: 'MainPage', clearStack: true };
    }
    const lower = uri.toLowerCase();
    if (lower.includes('signal.group')) {
      return { route: 'JoinGroupPage', param: { inviteUri: uri }, clearStack: true };
    }
    if (lower.includes('signal.tube')) {
      return { route: 'EditProxyPage', param: { proxyUri: uri }, clearStack: true };
    }
    if (lower.includes('signaldonations.org') || lower.includes('sgnl://ideal')) {
      return { route: 'DonationReturnPage', param: { returnUri: uri }, clearStack: true };
    }
    if (lower.includes('signal.me')) {
      return { route: 'ConversationSettingsPage', param: { linkUri: uri }, clearStack: true };
    }
    if (lower.includes('signal.link')) {
      return { route: 'CallLinkDetailsPage', param: { callLinkUri: uri }, clearStack: true };
    }
    return { route: 'MainPage', param: { deepLinkUri: uri }, clearStack: true };
  }

  private static guardRoute(state: ProtectedRouteState): DeepLinkDispatch {
    switch (state) {
      case ProtectedRouteState.PROMPT_PASSPHRASE:
        KeyCacheLock.setLocked(true);
        return { route: 'PassphrasePromptPage', clearStack: true };
      case ProtectedRouteState.CREATE_PASSPHRASE:
        return { route: 'PassphraseCreatePage', clearStack: true };
      case ProtectedRouteState.CREATE_SIGNAL_PIN:
        return { route: 'CreateSvrPinPage', clearStack: true };
      case ProtectedRouteState.CREATE_PROFILE_NAME:
        return { route: 'CreateProfilePage', clearStack: true };
      default:
        return { route: 'MainPage', clearStack: true };
    }
  }
}