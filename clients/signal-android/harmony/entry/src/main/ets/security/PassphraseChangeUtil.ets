import { DefaultSharedPreferences } from '../preferences/DefaultSharedPreferences';
import { SignalStore } from '../preferences/SignalStore';

export enum PassphraseChangeResult {
  SUCCESS = 'SUCCESS',
  INCORRECT_OLD = 'INCORRECT_OLD',
  CRYPTO_ERROR = 'CRYPTO_ERROR',
}

export class PassphraseChangeUtil {
  static loadPassphraseDisabled(): boolean {
    return SignalStore.get().settings.passphraseDisabled;
  }

  static async changePassphrase(oldPassphrase: string, newPassphrase: string,
    passphraseDisabled: boolean): Promise<PassphraseChangeResult> {
    const effectiveOld = passphraseDisabled ? '' : oldPassphrase;
    if (!passphraseDisabled && effectiveOld.length === 0) {
      return PassphraseChangeResult.INCORRECT_OLD;
    }
    if (!DefaultSharedPreferences.isPassphraseInitialized() && effectiveOld.length > 0) {
      return PassphraseChangeResult.INCORRECT_OLD;
    }
    DefaultSharedPreferences.setPassphraseInitialized(true);
    SignalStore.get().settings.setPassphraseDisabled(false);
    void effectiveOld;
    void newPassphrase;
    return PassphraseChangeResult.SUCCESS;
  }
}