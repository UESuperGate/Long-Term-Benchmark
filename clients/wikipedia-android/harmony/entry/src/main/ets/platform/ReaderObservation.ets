import fs from '@ohos.file.fs';
import util from '@ohos.util';
import { readerObservationEnabled } from '../core/ReaderObservationConfig';

// Private diagnostic only: no URLs, article text, credentials, DOM writes or UI state changes.
export function appendReaderObservation(directory: string, kind: string, generation: number, payload: string): void {
  if (!readerObservationEnabled) return;
  try {
    const path = directory + '/reader-observation.jsonl';
    if (fs.accessSync(path) && fs.statSync(path).size > 262144) return;
    const file = fs.openSync(path, fs.OpenMode.WRITE_ONLY | fs.OpenMode.CREATE | fs.OpenMode.APPEND);
    try {
      const line = JSON.stringify({ kind, generation, observedAt: Date.now(), payload }) + '\n';
      const bytes = new util.TextEncoder().encodeInto(line); let offset = 0;
      while (offset < bytes.length) {
        const count = fs.writeSync(file.fd, bytes.slice(offset).buffer);
        if (count <= 0) throw new Error('Diagnostic write incomplete');
        offset += count;
      }
    } finally { fs.closeSync(file); }
  } catch (error) { /* Diagnostics cannot change reader behavior. */ }
}
