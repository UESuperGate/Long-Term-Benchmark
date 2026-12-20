import crypto from '@ohos.security.cryptoFramework';

// ProfileCipherOutputStream/InputStream wire framing: 12-byte random nonce,
// unpadded avatar bytes and a 16-byte authentication tag. Profile text buckets
// and NUL trimming do not apply to images or arbitrary binary avatar content.
function validateKey(key: Uint8Array): void {
  if (key.length !== 32) throw new Error('Invalid Signal profile avatar key');
}

function parameters(nonce: Uint8Array, tag: Uint8Array): crypto.GcmParamsSpec {
  return { algName: 'GcmParamsSpec', iv: { data: nonce },
    aad: { data: new Uint8Array(0) }, authTag: { data: tag } };
}

export async function encryptSignalProfileAvatar(key: Uint8Array, input: Uint8Array): Promise<Uint8Array> {
  validateKey(key);
  const ownedInput = new Uint8Array(input);
  let converted: crypto.SymKey | null = null;
  let nonce: Uint8Array | null = null;
  let encrypted: Uint8Array | null = null;
  try {
    nonce = (await crypto.createRandom().generateRandom(12)).data;
    if (nonce.length !== 12) throw new Error('Invalid Signal avatar nonce');
    converted = await crypto.createSymKeyGenerator('AES256').convertKey({ data: key });
    const cipher = crypto.createCipher('AES256|GCM');
    await cipher.init(crypto.CryptoMode.ENCRYPT_MODE, converted, parameters(nonce, new Uint8Array(16)));
    const finalBlock: crypto.DataBlob | null = await cipher.doFinal({ data: ownedInput });
    if (finalBlock === null) throw new Error('Signal avatar encryption returned no authentication tag');
    encrypted = finalBlock.data;
    if (encrypted.length !== ownedInput.length + 16) throw new Error('Invalid Signal avatar ciphertext');
    const result = new Uint8Array(12 + encrypted.length);
    result.set(nonce); result.set(encrypted, 12);
    return result;
  } finally {
    ownedInput.fill(0);
    if (nonce !== null) nonce.fill(0);
    if (encrypted !== null) encrypted.fill(0);
    if (converted !== null) converted.clearMem();
  }
}

// Return bytes only after GCM authenticates the entire object. In particular,
// never expose a streaming plaintext prefix to the image decoder or cache.
export async function decryptSignalProfileAvatar(key: Uint8Array, input: Uint8Array): Promise<Uint8Array> {
  validateKey(key);
  if (input.length < 28) throw new Error('Invalid Signal profile avatar length');
  const nonce = new Uint8Array(input.subarray(0, 12));
  const tag = new Uint8Array(input.subarray(input.length - 16));
  const encrypted = new Uint8Array(input.subarray(12, input.length - 16));
  let converted: crypto.SymKey | null = null;
  try {
    converted = await crypto.createSymKeyGenerator('AES256').convertKey({ data: key });
    const cipher = crypto.createCipher('AES256|GCM');
    await cipher.init(crypto.CryptoMode.DECRYPT_MODE, converted, parameters(nonce, tag));
    const finalBlock: crypto.DataBlob | null = await cipher.doFinal({ data: encrypted });
    // The platform returns null for authenticated empty plaintext. The call
    // above must still finish successfully: invalid tags reject before here.
    if (finalBlock === null && encrypted.length !== 0) throw new Error('Signal avatar decryption returned no plaintext');
    const plain = finalBlock === null ? new Uint8Array(0) : finalBlock.data;
    if (plain.length !== encrypted.length) {
      plain.fill(0);
      throw new Error('Invalid Signal avatar plaintext length');
    }
    return plain;
  } finally {
    nonce.fill(0); tag.fill(0); encrypted.fill(0);
    if (converted !== null) converted.clearMem();
  }
}
