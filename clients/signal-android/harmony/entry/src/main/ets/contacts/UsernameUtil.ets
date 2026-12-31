/** Mirrors UsernameUtil.isValidUsernameForSearch (spec / Android core util). */
export class UsernameUtil {
  private static readonly SEARCH_PATTERN: RegExp =
    /^@?[a-zA-Z_][a-zA-Z0-9_]{2,31}(.[0-9]+)?$/;

  static isValidUsernameForSearch(username: string): boolean {
    return UsernameUtil.SEARCH_PATTERN.test(username.trim());
  }

  static normalizeForLookup(username: string): string {
    let value = username.trim();
    if (value.startsWith('@')) {
      value = value.substring(1);
    }
    return value;
  }
}