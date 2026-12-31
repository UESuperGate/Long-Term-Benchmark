import fs from '@ohos.file.fs';
import { LogFileProvider } from './LogFileProvider';

export class LogFileCleaner {
  static clean(provider: LogFileProvider, maxLogFileCount: number): void {
    const files = provider.listLogFiles();
    const dropCount = files.length > maxLogFileCount ? files.length - maxLogFileCount : 0;
    for (let i = 0; i < dropCount; i++) {
      try {
        fs.unlinkSync(files[i]);
      } catch (_e) {
      }
    }
  }
}