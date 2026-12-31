const DISPLAY_TO_STORAGE: Map<string, string> = new Map([
  ['#', 'O'],
  ['=', '0'],
]);

const ILLEGAL_CHAR_PATTERN: RegExp = /[^0-9a-zA-Z#=]/g;

export function removeIllegalCharacters(input: string): string {
  return input.replace(ILLEGAL_CHAR_PATTERN, '');
}

export function formatForStorage(input: string): string {
  let result = '';
  for (let i = 0; i < input.length; i++) {
    const c = input.charAt(i);
    result += DISPLAY_TO_STORAGE.get(c) ?? c;
  }
  return result;
}

export function normalizeEnteredKey(input: string): string {
  return removeIllegalCharacters(formatForStorage(input)).toUpperCase();
}

export function isBackupKeyMatch(entered: string, backupKeyDisplay: string): boolean {
  const normalizedEntered = normalizeEnteredKey(entered);
  const normalizedExpected = normalizeEnteredKey(backupKeyDisplay);
  return normalizedEntered.length > 0 &&
    normalizedEntered.toLowerCase() === normalizedExpected.toLowerCase();
}

export function shouldShowIncorrectKeyError(entered: string, backupKeyDisplay: string): boolean {
  const normalizedEntered = normalizeEnteredKey(entered);
  const normalizedExpected = normalizeEnteredKey(backupKeyDisplay);
  return normalizedEntered.length >= normalizedExpected.length &&
    normalizedEntered.toLowerCase() !== normalizedExpected.toLowerCase();
}

export function formatBackupKeyChunks(input: string, chunkSize: number = 4): string {
  const compact = removeIllegalCharacters(input).toUpperCase();
  const chunks: string[] = [];
  for (let i = 0; i < compact.length; i += chunkSize) {
    chunks.push(compact.substring(i, i + chunkSize));
  }
  return chunks.join(' ');
}