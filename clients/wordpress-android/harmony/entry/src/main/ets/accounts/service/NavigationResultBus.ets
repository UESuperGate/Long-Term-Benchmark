export class NavigationResultBus {
  private static usernameChangeResult: string = '';

  static setUsernameResult(value: string): void {
    NavigationResultBus.usernameChangeResult = value;
  }

  static consumeUsernameResult(): string {
    const value = NavigationResultBus.usernameChangeResult;
    NavigationResultBus.usernameChangeResult = '';
    return value;
  }
}