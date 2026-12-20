// Ported from org.wordpress.android.fluxc.encryption.*
// Pairs with platform/SecureCredentials.ets (Asset 32B AES-GCM key storage).

export interface EncryptedEnvelopeMetadata {
  schema: number;
  algorithm: string;
  keyAlias: string;
  hasIv: boolean;
  hasCiphertext: boolean;
}

export function validateEncryptedEnvelopeJson(rawJson: string): EncryptedEnvelopeMetadata | null {
  const clean = rawJson.trim();
  if (!clean) {
    return null;
  }
  try {
    const parsed = JSON.parse(clean) as Record<string, Object>;
    const schema = Number(parsed['schema'] || 0);
    const iv = typeof parsed['iv'] === 'string' ? (parsed['iv'] as string) : '';
    const ciphertext = typeof parsed['ciphertext'] === 'string' ? (parsed['ciphertext'] as string) : '';
    if (schema < 1 || !iv || !ciphertext) {
      return null;
    }
    return {
      schema,
      algorithm: 'AES-256-GCM',
      keyAlias: 'wordpress_credentials_key_v2',
      hasIv: iv.length > 0,
      hasCiphertext: ciphertext.length > 0,
    };
  } catch {
    return null;
  }
}

export function redactSecretValue(secret: string, keepTail: number = 4): string {
  const trimmed = secret.trim();
  if (!trimmed) {
    return '';
  }
  if (trimmed.length <= keepTail) {
    return '****';
  }
  return '****' + trimmed.slice(trimmed.length - keepTail);
}
