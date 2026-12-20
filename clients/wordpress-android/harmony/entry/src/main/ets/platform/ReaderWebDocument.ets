import util from '@ohos.util';

// ArkWeb requires encoded data when no base URL is supplied. Raw '#' in the
// original renderer CSS otherwise becomes a URL fragment and truncates HTML.
// Base64 transports every original UTF-8 byte while keeping an opaque origin.
export function readerWebDocument(document:string):string {
  return new util.Base64Helper().encodeToStringSync(new util.TextEncoder().encodeInto(document));
}
