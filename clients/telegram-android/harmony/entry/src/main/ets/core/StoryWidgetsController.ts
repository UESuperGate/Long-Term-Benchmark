import { AccountInstance } from './AccountInstance';

export class StoryWidgetsController {
  private readonly account: AccountInstance;
  stealthActiveUntilMs: number = 0;
  storyReactionCount: number = 0;
  storyLinkUrl: string = '';
  storyWeatherTempC: number | null = null;
  storyWeatherFahrenheit: boolean = false;

  constructor(account: AccountInstance) {
    this.account = account;
    this.stealthActiveUntilMs = this.account.storage.getNumber('stories', 'stealth_until', 0);
  }

  activateStealthMode(expiryMs: number, confirm: boolean): boolean {
    if (!confirm) {
      return false;
    }
    this.stealthActiveUntilMs = expiryMs;
    this.account.storage.putNumber('stories', 'stealth_until', expiryMs);
    return true;
  }

  tapReactionWidget(shouldFail: boolean = false): boolean {
    if (shouldFail) {
      return false;
    }
    this.storyReactionCount += 1;
    return true;
  }

  attachStoryLink(url: string, confirm: boolean, shouldFail: boolean = false): boolean {
    if (!confirm || shouldFail || url.trim().length === 0) {
      return false;
    }
    this.storyLinkUrl = url.trim();
    return true;
  }

  attachWeatherWidget(tempC: number, fahrenheit: boolean): void {
    this.storyWeatherTempC = tempC;
    this.storyWeatherFahrenheit = fahrenheit;
  }
}
