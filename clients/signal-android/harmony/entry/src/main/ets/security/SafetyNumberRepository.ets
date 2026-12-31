import { cryptoFramework } from '@kit.CryptoArchitectureKit';

export type AutoVerifyState = 'NONE' | 'VERIFYING' | 'VERIFIED' | 'UNAVAILABLE_TEMPORARY' | 'UNAVAILABLE_PERMANENT';

export interface SafetyNumberParams {
  recipientId: string;
  recipientIdentity: string;
  verifiedState: boolean;
}

export class SafetyNumberRepository {
  static async generateNumericFingerprint(localIdentity: string, remoteIdentity: string): Promise<string | undefined> {
    if (remoteIdentity.length === 0) {
      return undefined;
    }
    const combined = `${localIdentity}:${remoteIdentity}`;
    const md = cryptoFramework.createMd('SHA256');
    await md.update({ data: new Uint8Array(new TextEncoder().encode(combined)) });
    const digest = await md.digest();
    const digits = Array.from(digest.data)
      .map((b) => `${b % 10}`)
      .join('');
    return digits.substring(0, 60);
  }

  static formatGrouped(digits: string): string {
    const parts: string[] = [];
    for (let i = 0; i < digits.length; i += 5) {
      parts.push(digits.substring(i, i + 5));
    }
    return parts.join('\n');
  }

  static compareQr(localDigits: string, scanned: string): boolean {
    const normalize = (s: string): string => s.replace(/\D/g, '');
    return normalize(localDigits) === normalize(scanned) && normalize(scanned).length === 60;
  }

  static setVerified(recipientId: string, verified: boolean): void {
    console.info(`[SafetyNumber] ${recipientId} verified=${verified}`);
  }

  static async autoVerify(_recipientId: string): Promise<AutoVerifyState> {
    return 'UNAVAILABLE_PERMANENT';
  }
}