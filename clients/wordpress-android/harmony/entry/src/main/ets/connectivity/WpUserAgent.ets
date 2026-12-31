/**
 * API User-Agent: system agent + app name/version.
 * WordPress-Android/libs/fluxc/.../UserAgent.kt:20
 */
export class WpUserAgent {
  private static appVersionLabel: string = 'WordPress/1.0.0';

  static configure(appName: string, versionName: string): void {
    WpUserAgent.appVersionLabel = `${appName}/${versionName}`;
  }

  static getApiUserAgent(): string {
    const systemAgent = 'HarmonyOS';
    return `${systemAgent} ${WpUserAgent.appVersionLabel}`.trim();
  }
}