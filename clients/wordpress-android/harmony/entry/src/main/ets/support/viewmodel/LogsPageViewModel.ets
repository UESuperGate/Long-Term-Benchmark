import { common } from '@kit.AbilityKit';
import fs from '@ohos.file.fs';
import { AppLogTag } from '../logging/AppLogTag';
import { AppLog } from '../logging/AppLog';
import { LogFileProvider } from '../logging/LogFileProvider';
import { LogFileReader } from '../logging/LogFileReader';

export interface LogsPageFile {
  fileName: string
  filePath: string
  title: string
  subtitle: string
  logLines?: string[]
}

interface FormattedLogTitle {
  title: string;
  subtitle: string;
}

@ObservedV2
export class LogsPageViewModel {
  @Trace files: LogsPageFile[] = []
  @Trace loadFailedToast: boolean = false

  async loadFiles(context: common.Context): Promise<void> {
    this.loadFailedToast = false;
    try {
      const paths = LogFileProvider.fromContext(context).listLogFiles();
      const mapped: LogsPageFile[] = paths.map((filePath: string) => {
        const fileName = filePath.slice(filePath.lastIndexOf('/') + 1);
        const meta = LogsPageViewModel.formatTitleAndSubtitle(fileName);
        const file: LogsPageFile = {
          fileName,
          filePath,
          title: meta.title,
          subtitle: meta.subtitle,
          logLines: undefined
        };
        return file;
      });
      mapped.sort((a, b) => fs.statSync(b.filePath).mtime - fs.statSync(a.filePath).mtime);
      this.files = mapped;
    } catch (_e) {
      this.loadFailedToast = true;
      AppLog.e(AppLogTag.SUPPORT, `Error loading log files`);
    }
  }

  async openFile(file: LogsPageFile): Promise<LogsPageFile> {
    if (file.logLines !== undefined) {
      return file;
    }
    const lines = LogFileReader.readPreviewLines(file.filePath);
    const updated: LogsPageFile = {
      fileName: file.fileName,
      filePath: file.filePath,
      title: file.title,
      subtitle: file.subtitle,
      logLines: lines
    };
    const idx = this.files.findIndex((f) => f.filePath === file.filePath);
    if (idx >= 0) {
      this.files[idx] = updated;
    }
    return updated;
  }

  static formatTitleAndSubtitle(fileName: string): FormattedLogTitle {
    const nameWithoutExtension = fileName.includes('.') ?
      fileName.slice(0, fileName.lastIndexOf('.')) : fileName;
    const match = nameWithoutExtension
      .match(/^(\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2})([+-]\d{4})$/);
    if (match) {
      const iso = `${match[1]}${match[2].substring(0, 3)}:${match[2].substring(3)}`;
      const parsed = new Date(iso);
      if (!isNaN(parsed.getTime())) {
        const title = parsed.toLocaleDateString(undefined, { month: 'long', day: '2-digit', year: 'numeric' });
        const subtitle = parsed.toLocaleTimeString(undefined, { hour: 'numeric', minute: '2-digit', hour12: true });
        const formatted: FormattedLogTitle = { title, subtitle };
        return formatted;
      }
    }
    const fallback: FormattedLogTitle = { title: nameWithoutExtension, subtitle: '' };
    return fallback;
  }
}