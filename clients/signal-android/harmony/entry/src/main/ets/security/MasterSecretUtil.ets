import { DefaultSharedPreferences } from '../preferences/DefaultSharedPreferences';

export class MasterSecretUtil {
  static isPassphraseInitialized(): boolean {
    return DefaultSharedPreferences.isPassphraseInitialized();
  }
}