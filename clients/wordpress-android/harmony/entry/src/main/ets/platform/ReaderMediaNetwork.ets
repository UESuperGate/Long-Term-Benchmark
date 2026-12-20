import { TEST_READER_MEDIA_ORIGIN, TEST_READER_MEDIA_PROXY, TEST_READER_MEDIA_CA_PEM } from '../core/ProductProfile';
import { readerMediaConnection, RcpConnectionOptions } from '../core/ReaderMediaConnection';

// Explicit per-build public fixture inputs only. No global files, system CA,
// device DNS or ambient credentials are read or changed by the default app.
export function readerMediaNetwork(url:string):RcpConnectionOptions|undefined {
  return readerMediaConnection(url,{origin:TEST_READER_MEDIA_ORIGIN,proxyUrl:TEST_READER_MEDIA_PROXY,certificateAuthorityPem:TEST_READER_MEDIA_CA_PEM});
}
