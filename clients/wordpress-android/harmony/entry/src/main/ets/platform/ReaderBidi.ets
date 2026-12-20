import readerBidi, { ReaderBidiResult } from 'libwordpress_reader_bidi.so';
// Actual OS ICU/default-LTR analysis of the same full HTML passed to the
// original shell; no language heuristic or dir=auto replacement.
export function nativeReaderBidi(content:string):ReaderBidiResult {
  return readerBidi.analyze(content);
}
