import util from '@ohos.util';
import { EncryptedPreKey } from './EncryptedPreKey';

// Reuse the existing AES-GCM record store with a distinct non-ACI namespace.
export class PrivateRecord {
  private store: EncryptedPreKey;
  constructor(directory: string, name: string) {
    if (!/^[a-z0-9-]{1,60}$/.test(name)) throw new Error('Invalid private record name');
    this.store = new EncryptedPreKey(directory, 'workspace-' + name, 'incoming-messages');
  }

  async read(): Promise<string | null> {
    const bytes = await this.store.read();
    if (!bytes) return null;
    try { return new util.TextDecoder('utf-8', { fatal: true }).decodeToString(bytes); }
    finally { bytes.fill(0); }
  }

  async write(value: string): Promise<void> {
    const bytes = new util.TextEncoder().encodeInto(value);
    try {
      const prior = await this.store.read();
      if (prior) prior.fill(0);
      await this.store.write(bytes, prior !== null);
    } finally { bytes.fill(0); }
  }
}
