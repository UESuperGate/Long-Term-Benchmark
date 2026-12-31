import { SignalStore } from '../preferences/SignalStore';

export interface ProfileDraft {
  givenName: string;
  familyName: string;
  avatarUri?: string;
}

export class ProfileRepository {
  static load(): ProfileDraft {
    const store = SignalStore.get();
    return {
      givenName: store.account.getProfileGivenName(),
      familyName: store.account.getProfileFamilyName(),
    };
  }

  static async save(draft: ProfileDraft): Promise<boolean> {
    const given = draft.givenName.trim();
    if (given.length === 0) {
      return false;
    }
    const store = SignalStore.get();
    store.account.setProfileGivenName(given);
    store.account.setProfileFamilyName(draft.familyName.trim());
    await store.account.waitForPendingWrites();
    return true;
  }
}