import util from '@ohos.util';
import native from 'libsignalprobe.so';
import { EncryptedPreKey } from './EncryptedPreKey';
import { SIGNAL_ANDROID_VERSION } from './ProtocolProfile';
import { RegisteredAccount, RegistrationTransport, SenderCertificateHttpError } from './RegistrationTransport';
import { allSenderCertificateTypes, requiredSenderCertificateTypes, senderCertificateConstraint,
  SenderCertificateConstraint, SenderCertificateType } from '../core/SenderCertificatePolicy';

interface SenderCertificateRecord {
  origin: string;
  account: string;
  certificates: Record<string, string>;
  lastRotationTime: number;
}

// Service-issued public certificates are encrypted at rest with the existing
// OS-backed record store. Parsing always uses the selected real libsignal ABI.
// This class implements 8.30 metadata/refresh semantics only. 8.28 requires its
// separate process-local latch and markValid lifecycle before it can use a
// client manager. This class does not change or validate trust roots.
export class SenderCertificates {
  private static active: Map<string, Promise<void>> = new Map();
  private storage: EncryptedPreKey;
  private owner: string;
  private origin: string;
  private account: RegisteredAccount;

  constructor(directory: string, origin: string, account: RegisteredAccount, androidVersion: string) {
    if (androidVersion !== '8.30.0' || androidVersion !== SIGNAL_ANDROID_VERSION) {
      throw new Error('Sender certificate refresh requires the exact 8.30 client policy and packaged SDK');
    }
    if (!origin || origin.includes('\0') || !/^[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i.test(account.uuid)) {
      throw new Error('Invalid sender certificate owner');
    }
    this.origin = origin;
    this.account = account;
    this.owner = directory + ':' + account.uuid.toLowerCase();
    this.storage = new EncryptedPreKey(directory, account.uuid.toLowerCase(), 'sender-certificates');
  }

  private async exclusive<T>(operation: () => Promise<T>): Promise<T> {
    const previous = SenderCertificates.active.get(this.owner) ?? Promise.resolve();
    let release = (): void => {};
    const current = new Promise<void>((resolve: () => void) => { release = resolve; });
    SenderCertificates.active.set(this.owner, current);
    await previous;
    try { return await operation(); }
    finally {
      release();
      if (SenderCertificates.active.get(this.owner) === current) SenderCertificates.active.delete(this.owner);
    }
  }

  private async read(): Promise<SenderCertificateRecord> {
    const bytes = await this.storage.read();
    if (bytes === null) return { origin: this.origin, account: this.account.uuid,
      certificates: {}, lastRotationTime: 0 };
    try {
      const record = JSON.parse(new util.TextDecoder('utf-8', { fatal: true }).decodeToString(bytes)) as SenderCertificateRecord;
      if (!record || record.origin !== this.origin || record.account !== this.account.uuid || !record.certificates ||
          typeof record.certificates !== 'object' || Array.isArray(record.certificates) ||
          !Number.isSafeInteger(record.lastRotationTime) || record.lastRotationTime < 0) {
        throw new Error('Invalid sender certificate record');
      }
      for (const type of Object.keys(record.certificates)) {
        if ((type !== 'aci-only' && type !== 'aci-and-e164') || typeof record.certificates[type] !== 'string' ||
            record.certificates[type].length > 5464) throw new Error('Invalid stored sender certificate');
      }
      return record;
    } finally { bytes.fill(0); }
  }

  private async write(record: SenderCertificateRecord): Promise<void> {
    const existing = await this.storage.read();
    const replace = existing !== null;
    if (existing !== null) existing.fill(0);
    const bytes = new util.TextEncoder().encodeInto(JSON.stringify(record));
    try { await this.storage.write(bytes, replace); }
    finally { bytes.fill(0); }
  }

  private constraint(record: SenderCertificateRecord, phoneNumberless: boolean, sharing: number,
    now: number, serverTimeOffset: number): SenderCertificateConstraint {
    const expirations: Record<string, number | null> = {};
    for (const type of requiredSenderCertificateTypes(phoneNumberless, sharing)) {
      let bytes: Uint8Array | null = null;
      try {
        const encoded = record.certificates[type];
        if (typeof encoded !== 'string' || !encoded) { expirations[type] = null; continue; }
        bytes = new util.Base64Helper().decodeSync(encoded);
        expirations[type] = native.senderCertificateExpiration(bytes);
      } catch (_) { expirations[type] = null; }
      finally { if (bytes !== null) bytes.fill(0); }
    }
    return senderCertificateConstraint(requiredSenderCertificateTypes(phoneNumberless, sharing), expirations, now, serverTimeOffset);
  }

  async status(phoneNumberless: boolean, sharing: number, serverTimeOffset: number): Promise<SenderCertificateConstraint> {
    return this.exclusive(async (): Promise<SenderCertificateConstraint> =>
      this.constraint(await this.read(), phoneNumberless, sharing, Date.now(), serverTimeOffset));
  }

  // Mirrors RotateCertificateJob: commit each successful type separately, skip
  // only an HTTP rejection of a non-required type, propagate transport errors,
  // and mark rotation only when the complete pass has succeeded.
  async rotate(transport: RegistrationTransport, password: string, phoneNumberless: boolean,
    sharing: number, serverTimeOffset: number): Promise<SenderCertificateConstraint> {
    return this.exclusive(async (): Promise<SenderCertificateConstraint> => {
      const required: SenderCertificateType[] = requiredSenderCertificateTypes(phoneNumberless, sharing);
      const record = await this.read();
      for (const type of allSenderCertificateTypes(phoneNumberless)) {
        let bytes: Uint8Array;
        try { bytes = await transport.fetchSenderCertificate(this.account, password, type === 'aci-and-e164'); }
        catch (error) {
          if (error instanceof SenderCertificateHttpError && !required.includes(type)) continue;
          throw error as Error;
        }
        try { record.certificates[type] = bytes.length ? new util.Base64Helper().encodeToStringSync(bytes) : ''; }
        finally { bytes.fill(0); }
        await this.write(record);
      }
      record.lastRotationTime = Date.now();
      await this.write(record);
      return this.constraint(record, phoneNumberless, sharing, Date.now(), serverTimeOffset);
    });
  }
}
