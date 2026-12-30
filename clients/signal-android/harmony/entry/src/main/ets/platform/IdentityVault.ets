import { PrivateRecord } from './PrivateRecord';
import asset from '@ohos.security.asset';
import util from '@ohos.util';
import { BusinessError } from '@ohos.base';
import { IdentityRecord, IdentityVault, completeUsername } from '../core/IdentityFlow';

export class DeviceIdentityVault implements IdentityVault {
  static directory: string = '';
  private attributes(): asset.AssetMap {
    const attrs: asset.AssetMap = new Map();
    attrs.set(asset.Tag.ALIAS, new util.TextEncoder().encodeInto('signal.identity.workspace.v1'));
    return attrs;
  }

  private async legacy(): Promise<IdentityRecord> {
    const query = this.attributes();
    query.set(asset.Tag.RETURN_TYPE, asset.ReturnType.ALL);
    let rows: asset.AssetMap[];
    try {
      rows = await asset.query(query);
    } catch (error) {
      if ((error as BusinessError).code === 24000002) return new IdentityRecord();
      throw new Error('Identity storage unavailable.');
    }
    if (rows.length === 0) return new IdentityRecord();
    if (rows.length !== 1) throw new Error('Ambiguous identity record.');
    const secret = rows[0].get(asset.Tag.SECRET) as Uint8Array;
    if (!secret) throw new Error('Unreadable identity record.');
    try {
      return this.decode(new util.TextDecoder('utf-8', { fatal: true }).decodeToString(secret));
    } finally { secret.fill(0); }
  }

  private decode(text: string): IdentityRecord {
      const record = JSON.parse(text) as IdentityRecord;
      record.credentialRecords = record.credentialRecords ?? [];
      if (!Array.isArray(record.contacts) || record.contacts.length > 12 ||
        record.contacts.some((name: string) => !completeUsername(name)) ||
        (record.draft !== '' && !completeUsername(record.draft)) || !Array.isArray(record.consumed) ||
        !Number.isSafeInteger(record.lockUntil) || record.lockUntil < 0) throw new Error('Invalid identity record.');
      return record;
  }

  private storage(): PrivateRecord {
    return new PrivateRecord(DeviceIdentityVault.directory, 'identity-v2');
  }

  async read(): Promise<IdentityRecord> {
    const text = await this.storage().read();
    return text === null ? this.legacy() : this.decode(text);
  }

  async write(value: IdentityRecord): Promise<void> {
    await this.storage().write(JSON.stringify(value));
  }
}
