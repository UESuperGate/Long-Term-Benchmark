import { bundleManager, common } from '@kit.AbilityKit';
import { deviceInfo } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { AppLogLevel, AppLogTag } from './AppLogTag';
import { LogFileCleaner } from './LogFileCleaner';
import { LogFileProvider } from './LogFileProvider';
import { LogFileWriter } from './LogFileWriter';

const LOG_DOMAIN = 0x0000;
const LOG_TAG = 'WordPress';
const MAX_ENTRIES = 99;

function escapeHtml(text: string): string {
  return text.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');
}

export class AppLog {
  static readonly HEADER_LINE_COUNT: number = 2;
  private static enableRecordingFlag: boolean = false;
  private static appInfoHeader: string = '';
  private static deviceInfoHeader: string = '';
  private static entries: AppLogEntry[] = [];
  private static logFileWriter: LogFileWriter | undefined;

  static enableRecording(enable: boolean): void {
    AppLog.enableRecordingFlag = enable;
  }

  static async ensureHeaders(context: common.Context): Promise<void> {
    if (AppLog.appInfoHeader.length === 0) {
      await AppLog.refreshHeaders(context);
    }
  }

  static async enableLogFilePersistence(context: common.Context, maxLogCount: number): Promise<void> {
    await AppLog.refreshHeaders(context);
    const provider = LogFileProvider.fromContext(context);
    LogFileCleaner.clean(provider, maxLogCount);
    const fileId = AppLog.iso8601FileId(new Date());
    AppLog.logFileWriter = new LogFileWriter(provider, fileId);
    AppLog.logFileWriter.write(`${AppLog.appInfoHeader}\n`);
    AppLog.logFileWriter.write(`${AppLog.deviceInfoHeader}\n`);
  }

  static d(tag: AppLogTag, message: string): void {
    hilog.debug(LOG_DOMAIN, `${LOG_TAG}-${tag}`, '%{public}s', message);
    AppLog.addEntry(tag, AppLogLevel.D, message);
  }

  static i(tag: AppLogTag, message: string): void {
    hilog.info(LOG_DOMAIN, `${LOG_TAG}-${tag}`, '%{public}s', message);
    AppLog.addEntry(tag, AppLogLevel.I, message);
  }

  static e(tag: AppLogTag, message: string): void {
    hilog.error(LOG_DOMAIN, `${LOG_TAG}-${tag}`, '%{public}s', message);
    AppLog.addEntry(tag, AppLogLevel.E, message);
  }

  static w(tag: AppLogTag, message: string): void {
    hilog.warn(LOG_DOMAIN, `${LOG_TAG}-${tag}`, '%{public}s', message);
    AppLog.addEntry(tag, AppLogLevel.W, message);
  }

  static toHtmlList(): string[] {
    const items: string[] = [];
    items.push(`<strong>${escapeHtml(AppLog.appInfoHeader)}</strong>`);
    items.push(`<strong>${escapeHtml(AppLog.deviceInfoHeader)}</strong>`);
    const snapshot = AppLog.entries.slice();
    for (let i = 0; i < snapshot.length; i++) {
      items.push(snapshot[i].toHtml());
    }
    return items;
  }

  static toPlainText(): string {
    const sb: string[] = [];
    sb.push(AppLog.appInfoHeader);
    sb.push(AppLog.deviceInfoHeader);
    sb.push('');
    const snapshot = AppLog.entries.slice();
    for (let lineNum = 1; lineNum <= snapshot.length; lineNum++) {
      const padded = lineNum.toString().padStart(2, '0');
      sb.push(`${padded} - ${snapshot[lineNum - 1].toPlainLine()}`);
    }
    return sb.join('\n');
  }

  private static addEntry(tag: AppLogTag, level: AppLogLevel, text: string): void {
    if (!AppLog.enableRecordingFlag) {
      return;
    }
    const entry = new AppLogEntry(level, text ?? 'null', tag);
    if (AppLog.entries.length >= MAX_ENTRIES) {
      AppLog.entries.shift();
    }
    AppLog.entries.push(entry);
    if (AppLog.logFileWriter !== undefined) {
      AppLog.logFileWriter.write(entry.toPlainLine());
    }
  }

  private static async refreshHeaders(context: common.Context): Promise<void> {
    AppLog.appInfoHeader = await AppLog.buildAppInfoHeader(context);
    AppLog.deviceInfoHeader = AppLog.buildDeviceInfoHeader();
  }

  private static async buildAppInfoHeader(context: common.Context): Promise<string> {
    try {
      const bundleInfo =
        await bundleManager.getBundleInfoForSelf(bundleManager.BundleFlag.GET_BUNDLE_INFO_WITH_APPLICATION);
      let appName = 'Unknown';
      try {
        appName = await context.resourceManager.getStringValue(bundleInfo.appInfo.labelId);
      } catch (_e) {
        appName = bundleInfo.name;
      }
      return `${appName} - ${bundleInfo.versionName} - Version code: ${bundleInfo.versionCode}`;
    } catch (_e) {
      return 'Unknown - 1.0.0 - Version code: 0';
    }
  }

  private static buildDeviceInfoHeader(): string {
    const name = deviceInfo.marketName || deviceInfo.productModel || 'Unknown';
    return `HarmonyOS device name: ${name}`;
  }

  static iso8601FileId(date: Date): string {
    const pad = (n: number): string => n.toString().padStart(2, '0');
    const offsetMin = -date.getTimezoneOffset();
    const sign = offsetMin >= 0 ? '+' : '-';
    const abs = Math.abs(offsetMin);
    const oh = Math.floor(abs / 60).toString().padStart(2, '0');
    const om = (abs % 60).toString().padStart(2, '0');
    return `${date.getFullYear()}-${pad(date.getMonth() + 1)}-${pad(date.getDate())}` +
      `T${pad(date.getHours())}:${pad(date.getMinutes())}:${pad(date.getSeconds())}${sign}${oh}${om}`;
  }

}

class AppLogEntry {
  private readonly level: AppLogLevel;
  private readonly text: string;
  private readonly date: Date;
  private readonly tag: AppLogTag;

  constructor(level: AppLogLevel, text: string, tag: AppLogTag) {
    this.level = level;
    this.text = text;
    this.date = new Date();
    this.tag = tag;
  }

  private formatLogDate(): string {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    const d = this.date;
    const utcMonth = months[d.getUTCMonth()];
    const utcDay = d.getUTCDate().toString().padStart(2, '0');
    const utcHour = d.getUTCHours().toString().padStart(2, '0');
    const utcMin = d.getUTCMinutes().toString().padStart(2, '0');
    return `${utcMonth}-${utcDay} ${utcHour}:${utcMin}`;
  }

  toHtml(): string {
    const encoded = escapeHtml(this.text).replace(/\n/g, '<br />');
    return `[${this.formatLogDate()} ${this.tag} ${this.level}] ${encoded}`;
  }

  toPlainLine(): string {
    return `[${this.formatLogDate()} ${this.tag}] ${this.text}\n`;
  }
}