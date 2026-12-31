import { SignalStore } from '../preferences/SignalStore';
import { ClockSkewDetector } from './ClockSkewDetector';
import { KeyCacheLock } from './KeyCacheLock';
import { MasterSecretUtil } from './MasterSecretUtil';

export enum ProtectedRouteState {
  NORMAL = 0,
  CREATE_PASSPHRASE = 1,
  PROMPT_PASSPHRASE = 2,
  UI_BLOCKING_UPGRADE = 3,
  WELCOME_PUSH_SCREEN = 4,
  ENTER_SIGNAL_PIN = 5,
  CREATE_PROFILE_NAME = 6,
  CREATE_SIGNAL_PIN = 7,
  TRANSFER_ONGOING = 8,
  TRANSFER_LOCKED = 9,
  CHANGE_NUMBER_LOCK = 10,
  TRANSFER_OR_RESTORE = 11,
  RESUME_LINKING_REG = 12,
  CLOCK_SKEW = 13,
  RESUME_REGISTRATION = 14,
}

export interface ProtectedRouteContext {
  currentPageName?: string;
  uiBlockingMigrationRunning?: boolean;
  applicationMigrationPending?: boolean;
  transferOngoing?: boolean;
  userMustSetProfileName?: boolean;
  userMustCreateSignalPin?: boolean;
  restoreDecisionPending?: boolean;
}

export class ProtectedRouteEvaluator {
  static evaluate(context: ProtectedRouteContext = {}): ProtectedRouteState {
    const locked = KeyCacheLock.isLocked();
    const store = SignalStore.get();

    if (!MasterSecretUtil.isPassphraseInitialized()) {
      return ProtectedRouteState.CREATE_PASSPHRASE;
    }
    if (locked) {
      return ProtectedRouteState.PROMPT_PASSPHRASE;
    }
    if (context.uiBlockingMigrationRunning === true || context.applicationMigrationPending === true) {
      return ProtectedRouteState.UI_BLOCKING_UPGRADE;
    }
    if (!store.registration.getHasPromptedPushRegistration()) {
      return ProtectedRouteState.WELCOME_PUSH_SCREEN;
    }
    if (ProtectedRouteEvaluator.shouldResumeLinkingRegistration(context)) {
      return ProtectedRouteState.RESUME_LINKING_REG;
    }
    if (ProtectedRouteEvaluator.shouldResumeRegistration(store)) {
      return ProtectedRouteState.RESUME_REGISTRATION;
    }
    if (ProtectedRouteEvaluator.userCanTransferOrRestore(store, context)) {
      return ProtectedRouteState.TRANSFER_OR_RESTORE;
    }
    if (store.storageService.getNeedsAccountRestore()) {
      return ProtectedRouteState.ENTER_SIGNAL_PIN;
    }
    if (context.userMustSetProfileName === true) {
      return ProtectedRouteState.CREATE_PROFILE_NAME;
    }
    if (context.userMustCreateSignalPin === true &&
      context.currentPageName !== 'CreateSvrPinPage') {
      return ProtectedRouteState.CREATE_SIGNAL_PIN;
    }
    if (context.transferOngoing === true && context.currentPageName !== 'OldDeviceTransferPage') {
      return ProtectedRouteState.TRANSFER_ONGOING;
    }
    if (store.misc.isOldDeviceTransferLocked()) {
      return ProtectedRouteState.TRANSFER_LOCKED;
    }
    if (store.misc.isChangeNumberLocked() && context.currentPageName !== 'ChangeNumberLockPage') {
      return ProtectedRouteState.CHANGE_NUMBER_LOCK;
    }
    if (ClockSkewDetector.isDetected() && context.currentPageName !== 'ClockSkewPage') {
      return ProtectedRouteState.CLOCK_SKEW;
    }
    return ProtectedRouteState.NORMAL;
  }

  private static shouldResumeLinkingRegistration(context: ProtectedRouteContext): boolean {
    const store = SignalStore.get();
    return store.account.isRegistered &&
      store.account.isLinkedDevice() &&
      !store.registration.isRegistrationComplete() &&
      context.restoreDecisionPending === true;
  }

  private static shouldResumeRegistration(store: SignalStore): boolean {
    return !store.registration.isRegistrationComplete();
  }

  private static userCanTransferOrRestore(store: SignalStore, context: ProtectedRouteContext): boolean {
    return !store.registration.isRegistrationComplete() && context.restoreDecisionPending === true;
  }
}

function buildProtectedRoutePageMap(): Record<ProtectedRouteState, string | undefined> {
  const map: Record<ProtectedRouteState, string | undefined> = {} as Record<ProtectedRouteState, string | undefined>;
  map[ProtectedRouteState.NORMAL] = undefined;
  map[ProtectedRouteState.CREATE_PASSPHRASE] = 'PassphraseCreatePage';
  map[ProtectedRouteState.PROMPT_PASSPHRASE] = 'PassphrasePromptPage';
  map[ProtectedRouteState.UI_BLOCKING_UPGRADE] = 'ApplicationMigrationPage';
  map[ProtectedRouteState.WELCOME_PUSH_SCREEN] = 'WelcomePage';
  map[ProtectedRouteState.ENTER_SIGNAL_PIN] = 'PinRestorePage';
  map[ProtectedRouteState.CREATE_PROFILE_NAME] = 'CreateProfilePage';
  map[ProtectedRouteState.CREATE_SIGNAL_PIN] = 'CreateSvrPinPage';
  map[ProtectedRouteState.TRANSFER_ONGOING] = 'OldDeviceTransferPage';
  map[ProtectedRouteState.TRANSFER_LOCKED] = 'OldDeviceTransferPage';
  map[ProtectedRouteState.CHANGE_NUMBER_LOCK] = 'ChangeNumberLockPage';
  map[ProtectedRouteState.TRANSFER_OR_RESTORE] = 'QuickstartRestorePage';
  map[ProtectedRouteState.RESUME_LINKING_REG] = 'DeviceProvisioningPage';
  map[ProtectedRouteState.CLOCK_SKEW] = 'ClockSkewPage';
  map[ProtectedRouteState.RESUME_REGISTRATION] = 'RegistrationPage';
  return map;
}

export const PROTECTED_ROUTE_PAGE: Record<ProtectedRouteState, string | undefined> = buildProtectedRoutePageMap();