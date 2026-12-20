/**
 * Version-gated Passkey 2FA Lifecycle module (`08_passkey_2fa_lifecycle`).
 * Baseline v8.30.3 does not support passkey 2FA setup/verification/reminders; final v8.34.0+ does.
 */

export interface Passkey2faEffect {
  name: string;
  [key: string]: unknown;
}

export class Passkey2faLifecycleStore {
  private readonly finalEnabled: boolean;
  private given: Record<string, any>;
  private state: Record<string, any>;
  private effects: Passkey2faEffect[] = [];

  constructor(finalEnabled: boolean, given: Record<string, any> = {}) {
    this.finalEnabled = finalEnabled;
    this.given = { ...given };
    const setupState = given.setupState || {};
    const verState = given.verificationState || {};
    this.state = {
      dialog: setupState.dialog || verState.dialog || 'none',
      step: null,
      action: null,
      actions: [] as Record<string, unknown>[],
      persistence: { verified: false },
      visible: false,
      intervalDays: 0,
      snoozeDays: 7,
    };
  }

  private assertFinal(): void {
    if (!this.finalEnabled) {
      throw new Error('Passkey 2FA lifecycle is absent in v8.30.3 baseline');
    }
  }

  private snapshot(): Record<string, any> {
    return {
      ...JSON.parse(JSON.stringify(this.state)),
      effects: this.effects.map(e => ({ ...e })),
    };
  }

  dispatch(event: { name: string; [key: string]: unknown }): Record<string, any> {
    this.assertFinal();
    this.effects = [];
    this.state.actions = [];
    this.state.action = null;

    switch (event.name) {
      case 'setUpPasskey': {
        const svc = this.given.setupService || {};
        this.effects.push({ name: 'startWebAuthnRegistration', count: 1 });
        if (svc.start === 'success') {
          this.state.dialog = 'in_progress';
          this.state.action = {
            name: 'create_passkey',
            relyingPartyId: svc.relyingPartyId,
            relyingPartyName: svc.relyingPartyName,
            userHandle: svc.userHandle,
            userName: svc.userName,
            allowedAlgorithms: svc.allowedAlgorithms,
            excludeCredentialIds: svc.excludeCredentialIds,
          };
          this.state.actions = [this.state.action];
        } else if (svc.start === 'too_many_methods') {
          this.state.dialog = {
            name: 'max_two_factor_methods',
            maxMethods: svc.maxMethods,
          };
        } else {
          this.state.dialog = 'none';
          this.state.action = { name: 'show_passkey_creation_failed' };
          this.state.actions = [this.state.action];
        }
        break;
      }

      case 'completeCreationCeremony': {
        const svc = this.given.setupService || {};
        if (event.result === 'user_canceled') {
          this.state.dialog = 'none';
          break;
        }
        if (event.result === 'failure') {
          this.state.dialog = 'none';
          this.state.action = { name: 'show_passkey_creation_failed' };
          this.state.actions = [this.state.action];
          break;
        }
        this.effects.push({
          name: 'finishWebAuthnRegistration',
          attestationObject: event.attestationObject,
          clientDataJson: event.clientDataJson,
          count: 1,
        });
        if (svc.finish === 'success') {
          this.state.dialog = 'none';
          this.state.action = {
            name: 'navigate_to_name_new_passkey',
            method: {
              id: svc.passkeyId,
              kind: 'passkey',
              name: null,
              createdAt: svc.createdAt,
            },
          };
          this.state.actions = [this.state.action];
        } else if (svc.finish === 'too_many_methods') {
          this.state.dialog = {
            name: 'max_two_factor_methods',
            maxMethods: svc.maxMethods,
          };
        } else {
          this.state.dialog = 'none';
          this.state.action = { name: 'show_passkey_creation_failed' };
          this.state.actions = [this.state.action];
        }
        break;
      }

      case 'selectPasskey': {
        const vsvc = this.given.verificationService || {};
        const refresh = vsvc.refresh || {};
        this.effects.push({ name: 'startVerification', count: 2 });
        this.state.step = {
          name: 'choose_method',
          hasAuthenticatorApp: Boolean(refresh.hasAuthenticatorApp),
        };
        this.state.dialog = 'passkey_in_progress';
        this.state.action = {
          name: 'authenticate_with_passkey',
          challenge: refresh.passkeyChallenge,
          relyingPartyId: refresh.relyingPartyId,
          timeoutSeconds: refresh.timeoutSeconds,
          allowedCredentialIds: refresh.allowedCredentialIds,
        };
        this.state.actions = [this.state.action];
        break;
      }

      case 'completeAssertionCeremony': {
        const vsvc = this.given.verificationService || {};
        this.effects.push({
          name: 'verifyPasskey',
          assertionJson: event.assertionJson,
          count: 1,
        });
        if (vsvc.verify === 'success') {
          this.effects.push({ name: 'markVerified', count: 1 });
          this.state.dialog = 'none';
          this.state.persistence = { verified: true };
          this.state.action = { name: 'verified', method: 'passkey' };
          this.state.actions = [this.state.action];
        } else {
          this.effects.push({ name: 'markVerified', count: 0 });
          this.state.dialog = 'passkey_failed';
          this.state.persistence = { verified: false };
        }
        break;
      }

      case 'evaluateReminder': {
        const acct = this.given.account || {};
        const rem = this.given.reminder || {};
        this.effects.push({ name: 'readReminderState', count: 1 });
        const intervalDays = rem.verifiedBefore ? 183 : 14;
        const snoozeDays = 7;
        const eligibleAccount = Boolean(acct.phoneNumberless && acct.hasTwoFactorMethods);
        const intervalReached = Number(rem.lastVerifiedAgeDays || 0) >= intervalDays;
        const snoozeCleared = !rem.snoozed || Number(rem.lastSeenAgeDays || 0) >= snoozeDays;
        this.state.intervalDays = intervalDays;
        this.state.snoozeDays = snoozeDays;
        this.state.visible = eligibleAccount && intervalReached && snoozeCleared;
        break;
      }

      default:
        throw new Error(`Unsupported Passkey2faLifecycle event: ${event.name}`);
    }

    return this.snapshot();
  }
}
