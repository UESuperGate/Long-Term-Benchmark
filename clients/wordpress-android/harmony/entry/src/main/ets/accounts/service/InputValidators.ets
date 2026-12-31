const EMAIL_RE: RegExp =
  /^[a-zA-Z0-9.!#$%&'*+/=?^_`{|}~-]+@[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?(?:\.[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?)+$/;

const URL_RE: RegExp =
  /^(https?:\/\/)?[^\s\/:]+\.[^\s\/:]+(?::[0-9]+)?(?:[\/?#][^\s]*)?$/i;

export function isValidEmail(value: string): boolean {
  return EMAIL_RE.test(value.trim());
}

export function isValidWebUrl(value: string): boolean {
  return URL_RE.test(value.trim());
}

/** Matches Android minimum password rules used in account settings. */
export function isValidAccountPassword(value: string): boolean {
  const trimmed = value.trim();
  return trimmed.length >= 7;
}