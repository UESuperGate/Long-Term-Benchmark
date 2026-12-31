import { common } from '@kit.AbilityKit';
import { AppLogTag } from '../logging/AppLogTag';
import { AppLog } from '../logging/AppLog';
import { LogShareHelper } from '../logging/LogShareHelper';
import { LogsPageFile } from './LogsPageViewModel';

export interface LogsDetailArguments {
  fileName: string
  filePath: string
  title: string
  subtitle: string
  logLines?: string[]
}

@ObservedV2
export class LogsDetailPageViewModel {
  @Trace fileName: string = ''
  @Trace filePath: string = ''
  @Trace title: string = ''
  @Trace lines: string[] = []

  load(file: LogsDetailArguments): void {
    this.fileName = file.fileName;
    this.filePath = file.filePath;
    this.title = file.title;
    const lines = file.logLines ?? [];
  this.lines = lines;
  }

  static fromLogsPageFile(file: LogsPageFile): LogsDetailArguments {
    return {
      fileName: file.fileName,
      filePath: file.filePath,
      title: file.title,
      subtitle: file.subtitle,
      logLines: file.logLines
    };
  }

  async share(context: common.UIAbilityContext, subject: string): Promise<'ok' | 'general' | 'share'> {
    let cached = '';
    try {
      cached = LogShareHelper.copyLogToShareCache(context, this.filePath, this.fileName);
    } catch (_copy) {
      AppLog.e(AppLogTag.SUPPORT, 'Error preparing log file for sharing');
      return 'general';
    }
    try {
      await LogShareHelper.shareLogFile(context, cached, subject);
      return 'ok';
    } catch (_shareErr) {
      AppLog.e(AppLogTag.SUPPORT, 'Error sharing log file');
      return 'share';
    }
  }
}