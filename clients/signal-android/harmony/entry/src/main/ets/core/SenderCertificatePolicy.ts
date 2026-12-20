// Source: frozen 8.30 SealedSenderConstraint (time-based) and frozen 8.28
// checkAndSetValidity (process-local AtomicBoolean). Never substitute one for
// the other. Parsing belongs to the real SDK; neither validates signatures.
export type SenderCertificateType = 'aci-only' | 'aci-and-e164';
export interface SenderCertificateConstraint {
  expiresAt: number | null;
  isMet: boolean;
  shouldRotate: boolean;
}
export interface SenderCertificateCheck828 {
  isMet: boolean;
  shouldRotate: boolean;
}

// This is one invocation of 8.28 checkAndSetValidity, not a time predicate.
// Missing/near-expiry/malformed bytes request rotation but DO NOT reset an
// already true AtomicBoolean. RotateCertificateJob calls markValid
// directly. The latch starts false again only with a new app process.
export function checkSenderCertificateValidity828(wasValid: boolean, required: SenderCertificateType[],
  expirations: Record<string, number | null>, now: number): SenderCertificateCheck828 {
  if (typeof wasValid !== 'boolean' || !Number.isSafeInteger(now) || now < 0) {
    throw new Error('Invalid sender certificate process state');
  }
  for (const type of required) {
    if (type !== 'aci-only' && type !== 'aci-and-e164') throw new Error('Unknown sender certificate type');
    const expiry = expirations[type];
    if (!Number.isSafeInteger(expiry) || expiry === null || expiry < 0 || now > expiry - 86400000) {
      return { isMet: wasValid, shouldRotate: true };
    }
  }
  return { isMet: true, shouldRotate: false };
}

// Both frozen modern clients share these exact privacy rules. Rotation tries
// the full certificate before ACI-only, even when only the latter gates sends.
export function requiredSenderCertificateTypes(phoneNumberless: boolean, sharing: number): SenderCertificateType[] {
  if (!Number.isInteger(sharing) || sharing < 0 || sharing > 2) throw new Error('Invalid phone number sharing mode');
  return [!phoneNumberless && sharing === 1 ? 'aci-and-e164' : 'aci-only'];
}

export function allSenderCertificateTypes(phoneNumberless: boolean): SenderCertificateType[] {
  return phoneNumberless ? ['aci-only'] : ['aci-and-e164', 'aci-only'];
}

// 8.30 refresh/computeExpiresAt only; 8.28 must use its separate latch above.
export function senderCertificateConstraint(required: SenderCertificateType[],
  expirations: Record<string, number | null>, now: number, serverTimeOffset: number): SenderCertificateConstraint {
  if (!Number.isSafeInteger(now) || now < 0 || !Number.isSafeInteger(serverTimeOffset)) {
    throw new Error('Invalid sender certificate clock');
  }
  // The original uses Long.MAX_VALUE for an empty required-type set. An
  // explicit null sentinel preserves its predicates for every valid JS Date.
  if (!required.length) return { expiresAt: null, isMet: true, shouldRotate: false };
  let earliest: number | null = null;
  let missing = false;
  for (const type of required) {
    if (type !== 'aci-only' && type !== 'aci-and-e164') throw new Error('Unknown sender certificate type');
    const expiry = expirations[type];
    if (!Number.isSafeInteger(expiry) || expiry === null || expiry < 0) { missing = true; break; }
    earliest = earliest === null ? expiry : Math.min(earliest, expiry);
  }
  // computeExpiresAt returns zero immediately for missing/unparseable bytes;
  // the server offset is applied only after all required certificates exist.
  const expiresAt = missing || earliest === null ? 0 : earliest + serverTimeOffset;
  if (!Number.isSafeInteger(expiresAt)) throw new Error('Sender certificate clock overflow');
  return { expiresAt, isMet: now < expiresAt, shouldRotate: now > expiresAt - 86400000 };
}
