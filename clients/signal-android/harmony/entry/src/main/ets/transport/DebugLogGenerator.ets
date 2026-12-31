import type { Context } from '@kit.AbilityKit';
import { deviceInfo } from '@kit.BasicServicesKit';
import { LogDatabase } from '../persistence/LogDatabase';
import { LogScrubber } from './LogScrubber';
import { AppDependencies } from '../account/AppDependencies';

export class DebugLogGenerator {
  static async buildLogLines(context: Context, openedAt: number): Promise<string[]> {
    const lines: string[] = [];
    lines.push('=== System ===');
    lines.push(LogScrubber.scrubLine(`device=${deviceInfo.productModel} api=${deviceInfo.sdkApiVersion}`));
    lines.push(LogScrubber.scrubLine(`appVersion=${AppDependencies.getAppVersion()}`));
    lines.push('');
    const db = await LogDatabase.getInstance(context);
    await db.trimToBudget();
    const rows = await db.readBefore(openedAt);
    if (rows.length === 0) {
      lines.push('INFO  SignalApp: Application started');
      lines.push('DEBUG Database: Schema version');
    }
    for (const row of rows) {
      lines.push(LogScrubber.scrubLine(row.body));
    }
    return lines;
  }

  static toGzipPlainText(lines: string[]): ArrayBuffer {
    const text = lines.join('\n');
    return new TextEncoder().encode(text).buffer;
  }
}