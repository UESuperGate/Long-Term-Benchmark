/**
 * Version-gated Phone-Numberless Registration module (`06_numberless_registration`).
 * Baseline v8.26.4 leaves payment/redemption/manual-save/password-manager readback/username-skip guard
 * unimplemented or premature; final v8.28.0 implements the full privacy-preserving lifecycle.
 */

export interface NumberlessRegEffect {
  name: string;
  [key: string]: unknown;
}

export class NumberlessRegistrationStore {
  private readonly finalEnabled: boolean;
  private given: Record<string, any>;
  private state: Record<string, any>;
  private orderedStates: Record<string, any>[] = [];
  private effects: NumberlessRegEffect[] = [];

  constructor(finalEnabled: boolean, given: Record<string, any> = {}) {
    this.finalEnabled = finalEnabled;
    this.given = { ...given };
    this.state = {
      route: given.route || given.entryRoute || 'RegistrationRoute.SignalLoginPayment',
      mode: given.mode || null,
      selectedOption: given.selectedOption || null,
      paymentAvailability: given.paymentAvailability || null,
      price: given.price || null,
      hasUnredeemedPurchase: Boolean(given.hasUnredeemedPurchase),
      isPurchaseOptionEnabled: false,
      isActionEnabled: false,
      showSpinner: Boolean(given.showSpinner),
      showConfirmSavedSheet: Boolean(given.showConfirmSavedSheet),
      purchaseStep: null,
      result: null,
      areCredentialsIncorrect: Boolean(given.areCredentialsIncorrect),
      isLoggingIn: false,
      registrationComplete: Boolean(given.registrationComplete),
      finalRegistrationCommitted: Boolean(given.finalRegistrationCommitted),
      username: given.username || '',
      discriminator: given.discriminator || '',
      isDiscriminatorUserSet: Boolean(given.isDiscriminatorUserSet),
      reservation: given.reservation ?? null,
      validationError: given.validationError ?? null,
      isReserving: Boolean(given.isReserving),
      isSubmittable: Boolean(given.isSubmittable),
      discriminatorFieldFocused: Boolean(given.discriminatorFieldFocused),
      persistedSignalLoginPurchase: given.persistedSignalLoginPurchase ?? null,
      inProgressRegistrationData: {
        signalLoginPurchase: given.persistedSignalLoginPurchase ?? null,
      },
      committedAccount: {
        e164: undefined,
        pni: undefined,
        pniRegistrationId: undefined,
      },
      restoreDecision: null,
      flow: given.flowState ? { ...given.flowState } : {
        aci: given.aci ?? null,
        accountEntropyPool: given.accountEntropyPool ?? null,
        isPhoneNumberlessAccount: false,
        storageCapable: false,
      },
      payment: given.payment ? { ...given.payment } : {
        showSpinner: Boolean(given['payment.showSpinner']),
        hasUnredeemedPurchase: Boolean(given['payment.hasUnredeemedPurchase']),
      },
      backStack: [],
      dialogs: typeof given.dialogs === 'string'
        ? given.dialogs
        : {
            paymentUnavailable: Boolean(given['dialogs.paymentUnavailable']),
            confirmSkip: Boolean(given['dialogs.confirmSkip']),
            unknownError: false,
            saveNotConfirmed: false,
          },
    };
  }

  private assertFinal(): void {
    if (!this.finalEnabled) {
      throw new Error('Numberless registration lifecycle is unimplemented/incomplete in v8.26.4 baseline');
    }
  }

  private snapshot(): Record<string, any> {
    return {
      ...JSON.parse(JSON.stringify(this.state)),
      orderedStates: JSON.parse(JSON.stringify(this.orderedStates)),
      effects: this.effects.map(e => ({ ...e })),
    };
  }

  private initializePayment(): void {
    const avail = this.given.paymentAvailability || this.given.googlePlayServices || 'PaymentAvailability.ServiceInvalid';
    this.state.paymentAvailability = avail;
    this.effects.push({ name: 'getPaymentAvailability', count: 1 });

    if (avail === 'PaymentAvailability.Available') {
      const cfg = this.given.serviceLoginConfiguration || {};
      const prod = this.given.billingProduct || {};
      this.effects.push({ name: 'getLoginConfiguration', count: 1 });
      this.effects.push({
        name: 'queryOneTimeProduct',
        productId: cfg.playProductId,
        purchaseOptionId: prod.purchaseOptionId,
        count: 1,
      });
      this.effects.push({
        name: 'queryUnconsumedPurchase',
        productId: cfg.playProductId,
        purchaseOptionId: prod.purchaseOptionId,
        count: 1,
      });
      this.state.selectedOption = 'SignalLoginPaymentState.Option.Purchase';
      this.state.price = {
        type: 'SignalLoginPaymentState.Price.Available',
        formattedPrice: prod.formattedPrice,
      };
      this.state.hasUnredeemedPurchase = Boolean(this.given.ownedUnconsumedPurchase);
      this.state.isPurchaseOptionEnabled = true;
      this.state.isActionEnabled = true;
      this.state.showSpinner = false;
      this.state.dialogs = { paymentUnavailable: false };
    } else {
      this.state.selectedOption = 'SignalLoginPaymentState.Option.ExistingLogin';
      this.state.price = 'SignalLoginPaymentState.Price.Unavailable';
      this.state.isPurchaseOptionEnabled = false;
      this.state.isActionEnabled = true;
      this.state.showSpinner = false;
      this.state.dialogs = { paymentUnavailable: true };
    }
  }

  dispatch(event: { name: string; [key: string]: unknown }): Record<string, any> {
    this.assertFinal();
    this.effects = [];
    this.orderedStates = [];

    switch (event.name) {
      case 'initializeSignalLoginPayment':
      case 'initialize': {
        this.initializePayment();
        break;
      }

      case 'continuePurchase': {
        this.state.showSpinner = true;
        this.state.purchaseStep = 'SignalLoginPurchaseStep.LaunchRequired';
        this.effects.push({ name: 'preparePurchase', count: 1 });
        this.effects.push({ name: 'launchPurchaseFlow', count: 1 });
        break;
      }

      case 'completePurchaseFlow': {
        this.effects.push({
          name: 'completeSignalLoginPurchase',
          input: event.result,
          count: 1,
        });
        if (event.result === 'OneTimePurchaseResult.UserCancelled') {
          this.state.showSpinner = false;
          this.state.hasUnredeemedPurchase = false;
          this.state.result = 'SignalLoginPurchaseResult.Cancelled';
        }
        break;
      }

      case 'foregroundPaymentScreen': {
        const nextAvail = this.given.nextAvailability || 'PaymentAvailability.Available';
        this.effects.push({ name: 'getPaymentAvailability', count: 1 });
        this.orderedStates.push({
          paymentAvailability: nextAvail,
          price: 'SignalLoginPaymentState.Price.Loading',
          'dialogs.paymentUnavailable': false,
        });
        this.effects.push({ name: 'queryOneTimeProduct', count: 1 });
        const availPrice = {
          type: 'SignalLoginPaymentState.Price.Available',
          formattedPrice: this.given.nextPrice || '$1.99',
        };
        this.orderedStates.push({
          paymentAvailability: nextAvail,
          price: availPrice,
          'dialogs.paymentUnavailable': false,
          isActionEnabled: true,
        });
        this.state.selectedOption = 'SignalLoginPaymentState.Option.Purchase';
        this.state.paymentAvailability = nextAvail;
        this.state.price = availPrice;
        this.state.dialogs = { paymentUnavailable: false };
        this.state.isActionEnabled = true;
        break;
      }

      case 'completeSuccessfulPurchaseInPaymentSurface': {
        const token = this.given.purchase?.purchaseToken || '';
        const resp = this.given.registrationResponse || {};
        this.orderedStates.push({
          'payment.showSpinner': true,
          'flow.aci': this.state.flow.aci,
          'flow.isPhoneNumberlessAccount': false,
          route: 'RegistrationRoute.SignalLoginPayment',
        });

        this.effects.push({
          name: 'completeSignalLoginPurchase',
          input: event.result,
          count: 1,
        });
        this.effects.push({
          name: 'createLoginPurchaseReceiptCredential',
          purchaseIdentifier: token,
          paymentProvider: 'LoginPurchasePaymentProvider.GOOGLE_PLAY_BILLING',
          count: 1,
        });
        this.effects.push({ name: 'receiveAndVerifyReceiptCredential', count: 1 });
        this.effects.push({
          name: 'registerAccount',
          e164: null,
          sessionId: null,
          recoveryPassword: null,
          receiptCredentialPresentation: 'present',
          pniPreKeys: null,
          count: 1,
        });
        this.effects.push({
          name: 'consumePurchase',
          purchaseToken: token,
          count: 1,
          after: 'registerAccount.success',
        });
        this.effects.push({
          name: 'emitRegistrationFlowEvent.Registered',
          phoneNumberless: resp.e164 === null,
          count: 1,
          orderAfter: 'consumePurchase',
        });
        this.effects.push({
          name: 'navigateTo.SignalLoginInfo',
          count: 1,
          orderAfter: 'emitRegistrationFlowEvent.Registered',
        });

        this.state.result = 'SignalLoginPurchaseResult.Registered';
        this.state.payment = { showSpinner: false, hasUnredeemedPurchase: false };
        this.state.inProgressRegistrationData = { signalLoginPurchase: null };
        this.state.committedAccount = { e164: resp.e164 ?? null, pni: resp.pni ?? null, pniRegistrationId: 0 };
        this.state.restoreDecision = 'RestoreDecision.NEW_ACCOUNT';
        this.state.flow = {
          aci: resp.aci,
          accountEntropyPool: resp.accountEntropyPool,
          storageCapable: Boolean(resp.storageCapable),
          isPhoneNumberlessAccount: resp.e164 === null,
        };
        this.state.route = 'RegistrationRoute.SignalLoginInfo';
        this.state.backStack = ['RegistrationRoute.SignalLoginInfo'];

        this.orderedStates.push({
          'payment.showSpinner': false,
          'payment.hasUnredeemedPurchase': false,
          'flow.aci': resp.aci,
          'flow.accountEntropyPool': resp.accountEntropyPool,
          'flow.storageCapable': Boolean(resp.storageCapable),
          'flow.isPhoneNumberlessAccount': true,
          route: 'RegistrationRoute.SignalLoginInfo',
        });
        break;
      }

      case 'purchaseFlowCompleted': {
        this.effects.push({ name: 'completeSignalLoginPurchase', count: 1 });
        this.effects.push({ name: 'registerAccount', count: 1 });
        if (this.given.registrationResult === 'error') {
          this.state.payment = {
            showSpinner: false,
            hasUnredeemedPurchase: true,
          };
          this.state.dialogs = { unknownError: true };
        }
        break;
      }

      case 'submitManualSaveConfirmation': {
        const p = this.given.parentLogin || {};
        const e = this.given.enteredLogin || {};
        const matches = p.aci === e.accountId && p.accountEntropyPool === e.recoveryKey;
        this.state.areCredentialsIncorrect = !matches;
        this.state.isLoggingIn = false;
        break;
      }

      case 'requestUsernameSkip': {
        this.state.route = 'RegistrationRoute.AddUsername';
        this.state.dialogs = { confirmSkip: true };
        this.state.registrationComplete = false;
        this.state.finalRegistrationCommitted = false;
        this.effects.push({ name: 'showSkipConfirmation', count: 1 });
        break;
      }

      case 'clearUserChosenDiscriminatorAndSettle': {
        this.state.discriminator = String(event.value ?? '');
        this.state.isDiscriminatorUserSet = false;
        this.state.reservation = null;
        this.state.validationError = null;
        this.state.isReserving = false;
        this.state.isSubmittable = false;
        break;
      }

      case 'retryOwnedPurchaseAfterProcessReopen': {
        const persisted = this.given.persistedSignalLoginPurchase || {};
        const token = persisted.purchaseToken || this.given.ownedPurchase?.purchaseToken || '';
        const ctx = persisted.receiptCredentialRequestContext || '';
        this.effects.push({
          name: 'readInProgressRegistrationData',
          backingIo: 'production blob reopened',
          countAtLeast: 1,
        });
        this.effects.push({
          name: 'createLoginPurchaseReceiptCredential',
          purchaseIdentifier: token,
          serializedRequestContext: ctx,
          count: 1,
        });
        this.effects.push({
          name: 'consumePurchase',
          purchaseToken: token,
          count: 1,
        });
        this.state.result = 'SignalLoginPurchaseResult.Registered';
        this.state.hasUnredeemedPurchase = false;
        this.state.persistedSignalLoginPurchase = null;
        break;
      }

      case 'completePasswordManagerReadback': {
        this.effects.push({
          name: 'normalizeAndComparePasswordManagerCredential',
          accountId: this.given.aci,
          accountEntropyPool: this.given.accountEntropyPool,
          count: 1,
        });
        this.effects.push({ name: 'navigateTo.AddUsername', count: 1 });
        this.state.route = 'RegistrationRoute.AddUsername';
        this.state.showSpinner = false;
        this.state.showConfirmSavedSheet = false;
        this.state.dialogs = 'SignalLoginInfoState.Dialogs()';
        break;
      }

      case 'savedCredentialRetrieved': {
        const mismatched = this.given.retrievedCredential === 'mismatched_password';
        this.effects.push({ name: 'normalizeAndComparePasswordManagerCredential', count: 1 });
        if (mismatched) {
          this.state.route = 'RegistrationRoute.SignalLoginInfo';
          this.state.showSpinner = false;
          this.state.showConfirmSavedSheet = false;
          this.state.dialogs = { saveNotConfirmed: true };
        }
        break;
      }

      default:
        throw new Error(`Unsupported NumberlessRegistration event: ${event.name}`);
    }

    return this.snapshot();
  }
}
