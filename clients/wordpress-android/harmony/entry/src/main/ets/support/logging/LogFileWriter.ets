import fs from '@ohos.file.fs';
import { LogFileProvider } from './LogFileProvider';

export class LogFileWriter {
  private readonly filePath: string;
  private writeChain: Promise<void> = Promise.resolve();
  private writingFailed: boolean = false;

  constructor(provider: LogFileProvider, fileId: string) {
    const dir = provider.getLogDirectory();
    this.filePath = `${dir}/${fileId}.log`;
    try {
      fs.accessSync(this.filePath);
    } catch (_e) {
      const file = fs.openSync(this.filePath, fs.OpenMode.CREATE | fs.OpenMode.READ_WRITE);
      fs.closeSync(file);
    }
  }

  write(data: string): void {
    if (this.writingFailed) {
      return;
    }
    this.writeChain = this.writeChain.then(async () => {
      try {
        const file = fs.openSync(this.filePath, fs.OpenMode.READ_WRITE | fs.OpenMode.APPEND);
        fs.writeSync(file.fd, data);
        fs.fsyncSync(file.fd);
        fs.closeSync(file);
      } catch (_e) {
        this.writingFailed = true;
      }
    });
  }
}