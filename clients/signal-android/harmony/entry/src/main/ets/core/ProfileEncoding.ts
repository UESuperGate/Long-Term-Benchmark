// Signal ProfileCipher's original UTF-8 byte buckets, not JS character counts.
export type SignalProfileField = 'name' | 'about' | 'emoji' | 'phoneNumberSharing' | 'paymentAddress';

// Java String.getBytes(UTF_8) replaces an unpaired UTF-16 surrogate with '?'.
// Standard JS encoders use U+FFFD, which changes the original byte bucket.
export function profileJavaUtf8Input(text: string): string {
  let result = '';
  for (let index = 0; index < text.length; ++index) {
    const unit = text.charCodeAt(index);
    if (unit >= 0xd800 && unit <= 0xdbff) {
      const next = index + 1 < text.length ? text.charCodeAt(index + 1) : 0;
      if (next >= 0xdc00 && next <= 0xdfff) { result += text[index] + text[++index]; }
      else result += '?';
    } else result += unit >= 0xdc00 && unit <= 0xdfff ? '?' : text[index];
  }
  return result;
}

export function profileFieldPadding(field: SignalProfileField, byteLength: number): number {
  if (!Number.isSafeInteger(byteLength) || byteLength < 0) throw new Error('Invalid profile field length');
  let padded: number;
  if (field === 'name') padded = byteLength <= 53 ? 53 : 257;
  else if (field === 'about') padded = byteLength <= 128 ? 128 : byteLength < 254 ? 254 : 512;
  else if (field === 'emoji') padded = 32;
  else if (field === 'phoneNumberSharing') padded = 1;
  else if (field === 'paymentAddress') padded = 554;
  else throw new Error('Unknown Signal profile field');
  if (byteLength > padded) throw new Error('Signal profile field is too long');
  return padded;
}

export function profileUnpaddedLength(bytes: Uint8Array): number {
  let length = bytes.length;
  while (length > 0 && bytes[length - 1] === 0) --length;
  return length;
}

// ProfileCipher.encryptWithLength uses a signed LITTLE_ENDIAN int, unlike
// the text fields: trailing zero bytes are content and must not be trimmed.
export function profilePaymentContent(input: Uint8Array): Uint8Array {
  if (input.length > 550) throw new Error('Signal payment address is too long');
  const content = new Uint8Array(input.length + 4);
  new DataView(content.buffer).setInt32(0, input.length, true);
  content.set(input, 4);
  return content;
}

export function profilePaymentPlaintext(input: Uint8Array): Uint8Array {
  if (input.length < 4 || input.length > 554) throw new Error('Invalid Signal payment address framing');
  const length = new DataView(input.buffer, input.byteOffset, input.byteLength).getInt32(0, true);
  if (length < 0 || length > input.length - 4) throw new Error('Invalid Signal payment address length');
  return input.slice(4, 4 + length);
}
