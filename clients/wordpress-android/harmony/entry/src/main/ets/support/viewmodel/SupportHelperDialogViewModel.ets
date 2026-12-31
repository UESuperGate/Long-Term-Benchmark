import {
  SupportHelperDialogPendingAction
} from '../model/SupportHelperDialog/SupportHelperDialogTypes';

@ObservedV2
export class SupportHelperDialogViewModel {
  @Trace email: string = '';
  @Trace name: string = '';
  @Trace isNameInputHidden: boolean = false;
  @Trace showEmailError: boolean = false;
  @Trace pendingAction: SupportHelperDialogPendingAction = SupportHelperDialogPendingAction.NONE;

  @Trace confirmedEmail: string = '';
  @Trace confirmedName: string = '';

  init(emailSuggestion: string, nameSuggestion: string, hideNameInput: boolean): void {
    this.email = emailSuggestion;
    this.name = nameSuggestion;
    this.isNameInputHidden = hideNameInput;
    this.showEmailError = false;
    this.pendingAction = SupportHelperDialogPendingAction.NONE;
    this.confirmedEmail = '';
    this.confirmedName = '';
  }

  consumePendingAction(): SupportHelperDialogPendingAction {
    const action = this.pendingAction;
    this.pendingAction = SupportHelperDialogPendingAction.NONE;
    return action;
  }

  onEmailChanged(value: string): void {
    this.email = value;
    if (this.showEmailError && SupportHelperDialogViewModel.validateEmail(value)) {
      this.showEmailError = false;
    }
  }

  onNameChanged(value: string): void {
    this.name = value;
  }

  onCancelPressed(): void {
    this.pendingAction = SupportHelperDialogPendingAction.DISMISS;
  }

  onOkPressed(): void {
    if (!SupportHelperDialogViewModel.validateEmail(this.email)) {
      this.showEmailError = true;
      return;
    }
    this.confirmedEmail = this.email;
    this.confirmedName = this.name;
    this.pendingAction = SupportHelperDialogPendingAction.CONFIRMED;
  }

  /** Patterns.EMAIL_ADDRESS equivalent (ValidationUtils.kt / SubscribersAddPageViewModel). */
  static validateEmail(text: string): boolean {
    if (text.length === 0) {
      return false;
    }
    return /^[a-zA-Z0-9+._%\-]{1,256}@[a-zA-Z0-9][a-zA-Z0-9\-]*(\.[a-zA-Z0-9][a-zA-Z0-9\-]*)+$/.test(text);
  }
}