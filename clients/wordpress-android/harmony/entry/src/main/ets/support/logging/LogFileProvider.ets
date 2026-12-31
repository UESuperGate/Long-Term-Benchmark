import { common } from '@kit.AbilityKit';
import fs from '@ohos.file.fs';

const LOG_DIR_NAME = 'logs';

export class LogFileProvider {
  private readonly logsRoot: string;

  constructor(filesDir: string) {
    this.logsRoot = `${filesDir}/${LOG_DIR_NAME}`;
  }

  static fromContext(context: common.Context): LogFileProvider {
    return new LogFileProvider(context.filesDir);
  }

  getLogDirectory(): string {
    try {
      fs.accessSync(this.logsRoot);
    } catch (_e) {
      fs.mkdirSync(this.logsRoot);
    }
    return this.logsRoot;
  }

  listLogFiles(): string[] {
    const dir = this.getLogDirectory();
    try {
      const names = fs.listFileSync(dir);
      const paths: string[] = [];
      for (let i = 0; i < names.length; i++) {
        const path = `${dir}/${names[i]}`;
        if (fs.statSync(path).isFile()) {
          paths.push(path);
        }
      }
      paths.sort((a, b) => fs.statSync(a).mtime - fs.statSync(b).mtime);
      return paths;
    } catch (_e) {
      return [];
    }
  }
}