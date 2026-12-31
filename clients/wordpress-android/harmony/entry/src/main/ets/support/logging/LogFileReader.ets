import fs from '@ohos.file.fs';

export const MAX_LOG_PREVIEW_LINES = 100;
const TRUNCATED_SUFFIX = '... [truncated]';

export class LogFileReader {
  static readPreviewLines(filePath: string): string[] {
    try {
      const content = fs.readTextSync(filePath);
      const lines = content.split(/\r?\n/);
      const linesList: string[] = [];
      let count = 0;
      let index = 0;
      while (index < lines.length && count < MAX_LOG_PREVIEW_LINES) {
        linesList.push(lines[index]);
        count++;
        index++;
      }
      const hasMoreLines = index < lines.length;
      if (hasMoreLines) {
        linesList.push(TRUNCATED_SUFFIX);
      }
      return linesList;
    } catch (_e) {
      return [];
    }
  }
}