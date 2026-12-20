import asset from '@ohos.security.asset';
import crypto from '@ohos.security.cryptoFramework';
import util from '@ohos.util';
import { BusinessError } from '@ohos.base';

// One stable key per service/account, held in the OS credential store. Plain
// key bytes are borrowed only during the async consumer, then cleared.
export class SignalProfileKeyStore {
  private static active: Map<string, Promise<void>> = new Map();
  private owner: string;
  private alias: Uint8Array;

  constructor(origin: string, account: string, kind: 'aci' | 'registration' = 'aci') {
    const validOwner = kind === 'aci'
      ? /^[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i.test(account)
      : kind === 'registration' && /^\+[1-9][0-9]{7,14}$/.test(account);
    if (!origin || origin.includes('\0') || !validOwner) {
      throw new Error('Invalid Signal profile key owner');
    }
    this.owner = (kind === 'aci' ? 'signal.profile-key.v1:' : 'signal.registration-profile-key.v1:') +
      origin + ':' + account.toLowerCase();
    this.alias = new util.TextEncoder().encodeInto(this.owner);
    if (this.alias.length > 256) throw new Error('Signal profile key owner is too long');
  }

  static forRegistration(origin: string, number: string): SignalProfileKeyStore {
    return new SignalProfileKeyStore(origin, number, 'registration');
  }

  private attributes(): asset.AssetMap {
    const result: asset.AssetMap = new Map();
    result.set(asset.Tag.ALIAS, this.alias);
    return result;
  }

  private async existing(): Promise<Uint8Array | null> {
    const query = this.attributes();
    query.set(asset.Tag.RETURN_TYPE, asset.ReturnType.ALL);
    let rows: asset.AssetMap[];
    try { rows = await asset.query(query); }
    catch (error) {
      if ((error as BusinessError).code === 24000002) return null;
      throw error as Error;
    }
    if (rows.length === 0) return null;
    if (rows.length !== 1) {
      for (const row of rows) {
        const secret = row.get(asset.Tag.SECRET) as Uint8Array;
        if (secret) secret.fill(0);
      }
      throw new Error('Ambiguous Signal profile key');
    }
    const key = rows[0].get(asset.Tag.SECRET) as Uint8Array;
    if (!key || key.length !== 32) {
      if (key) key.fill(0);
      throw new Error('Invalid stored Signal profile key');
    }
    return key;
  }

  private async exclusive<T>(operation: () => Promise<T>): Promise<T> {
    const previous = SignalProfileKeyStore.active.get(this.owner) ?? Promise.resolve();
    let release = (): void => {};
    const current = new Promise<void>((resolve: () => void) => { release = resolve; });
    SignalProfileKeyStore.active.set(this.owner, current);
    await previous;
    try { return await operation(); }
    finally {
      release();
      if (SignalProfileKeyStore.active.get(this.owner) === current) SignalProfileKeyStore.active.delete(this.owner);
    }
  }

  async withKey<T>(create: boolean, consume: (key: Uint8Array) => Promise<T>): Promise<T> {
    return this.exclusive(async (): Promise<T> => {
      let key: Uint8Array | null = null;
      try {
        key = await this.existing();
        if (key === null) {
          if (!create) throw new Error('Signal profile key is missing');
          key = (await crypto.createRandom().generateRandom(32)).data;
          if (key.length !== 32) throw new Error('Invalid platform profile key generation');
          const value = this.attributes();
          value.set(asset.Tag.SECRET, key);
          value.set(asset.Tag.ACCESSIBILITY, asset.Accessibility.DEVICE_FIRST_UNLOCKED);
          value.set(asset.Tag.CONFLICT_RESOLUTION, asset.ConflictResolution.THROW_ERROR);
          try { await asset.add(value); }
          catch (error) {
            // Another ability/process may win initial creation. Read its key;
            // never overwrite it or upload a profile under the losing key.
            key.fill(0); key = null;
            key = await this.existing();
            if (key === null) throw error as Error;
          }
        }
        return await consume(key);
      } finally { if (key !== null) key.fill(0); }
    });
  }

  // Registration generates the profile key before the service returns its ACI.
  // Adopt that same key under the final owner; a restored or concurrent key
  // must agree, never be silently replaced by a fresh UI-generated key.
  async adoptRegisteredKey(input: Uint8Array): Promise<void> {
    if (input.length !== 32) throw new Error('Invalid registered Signal profile key');
    const offered = input.slice();
    try {
      await this.exclusive(async (): Promise<void> => {
        let current = await this.existing();
        try {
          if (current === null) {
            const value = this.attributes();
            value.set(asset.Tag.SECRET, offered);
            value.set(asset.Tag.ACCESSIBILITY, asset.Accessibility.DEVICE_FIRST_UNLOCKED);
            value.set(asset.Tag.CONFLICT_RESOLUTION, asset.ConflictResolution.THROW_ERROR);
            try { await asset.add(value); return; }
            catch (error) {
              current = await this.existing();
              if (current === null) throw error as Error;
            }
          }
          let different = 0;
          for (let index = 0; index < 32; index++) different |= current[index] ^ offered[index];
          if (different !== 0) throw new Error('Stored Signal profile key differs from the registered key');
        } finally { if (current !== null) current.fill(0); }
      });
    } finally { offered.fill(0); }
  }

  async remove(): Promise<void> {
    await this.exclusive(async (): Promise<void> => {
      try { await asset.remove(this.attributes()); }
      catch (error) {
        if ((error as BusinessError).code !== 24000002) throw error as Error;
      }
    });
  }
}
