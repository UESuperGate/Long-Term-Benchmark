import asset from '@ohos.security.asset';
import { BusinessError } from '@ohos.base';
import crypto from '@ohos.security.cryptoFramework';
import util from '@ohos.util';
import { RegisteredAccount, RegistrationCredentials } from './RegistrationTransport';

export interface RegistrationState {
  credentials: RegistrationCredentials;
  sessionId: string;
  account: RegisteredAccount | null;
}

export class RegistrationStateStore {
  private alias: Uint8Array;

  constructor(origin: string) {
    this.alias = new util.TextEncoder().encodeInto('signal.controlled-registration.v1:' + origin);
  }

  private key(): asset.AssetMap {
    const attributes: asset.AssetMap = new Map();
    attributes.set(asset.Tag.ALIAS, this.alias);
    return attributes;
  }

  async read(): Promise<RegistrationState | null> {
    const query = this.key();
    query.set(asset.Tag.RETURN_TYPE, asset.ReturnType.ALL);
    let rows: asset.AssetMap[];
    try { rows = await asset.query(query); }
    catch (error) {
      if ((error as BusinessError).code === 24000002) return null;
      throw error as Error;
    }
    if (rows.length === 0) return null;
    if (rows.length !== 1) throw new Error('Invalid Signal registration store');
    const secret = rows[0].get(asset.Tag.SECRET) as Uint8Array;
    if (!secret) throw new Error('Signal registration state is missing');
    try {
      const text = new util.TextDecoder('utf-8', { fatal: true }).decodeToString(secret);
      return JSON.parse(text) as RegistrationState;
    } finally { secret.fill(0); }
  }

  async write(state: RegistrationState): Promise<void> {
    const bytes = new util.TextEncoder().encodeInto(JSON.stringify(state));
    try {
      const attributes = this.key();
      attributes.set(asset.Tag.SECRET, bytes);
      attributes.set(asset.Tag.ACCESSIBILITY, asset.Accessibility.DEVICE_FIRST_UNLOCKED);
      attributes.set(asset.Tag.CONFLICT_RESOLUTION, asset.ConflictResolution.OVERWRITE);
      await asset.add(attributes);
    } finally { bytes.fill(0); }
  }

  async create(number: string): Promise<RegistrationState> {
    const random = crypto.createRandom();
    const bytes = (await random.generateRandom(32)).data;
    try {
      const credentials: RegistrationCredentials = {
        number, password: new util.Base64Helper().encodeToStringSync(bytes.slice(4)),
        registrationId: ((bytes[0] << 8 | bytes[1]) & 0x3fff) + 1,
        pniRegistrationId: ((bytes[2] << 8 | bytes[3]) & 0x3fff) + 1
      };
      const state: RegistrationState = { credentials, sessionId: '', account: null };
      await this.write(state);
      return state;
    } finally { bytes.fill(0); }
  }
}
