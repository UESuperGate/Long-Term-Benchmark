import { READER_CSS_BASE_URL } from '../core/ProductProfile';
import connection from '@ohos.net.connection';
import { NativeDrafts } from './NativeDrafts';
import { readerCssUpdate } from '../core/ReaderCss';
export class NativeReaderCss {
  private static metadataWrite:Promise<void>=Promise.resolve();
  private file:NativeDrafts;
  constructor(filesDir:string){this.file=new NativeDrafts(filesDir+'/reader-css.json');}
  url():Promise<string>{
    // Source shares a ReaderCssProvider. Concurrent article/background Webs
    // must not both read the old timestamp and invent different cache URLs.
    const operation=NativeReaderCss.metadataWrite.catch(()=>{}).then(()=>this.resolveUrl());
    NativeReaderCss.metadataWrite=operation.then(()=>{},()=>{});return operation;
  }
  private async resolveUrl():Promise<string>{
    let timestamp=0;const saved=await this.file.read();
    if(saved){try{const value=JSON.parse(saved) as Record<string,number>;if(Number.isSafeInteger(value['timestamp']))timestamp=value['timestamp'];}catch(error){}}
    let online=false;try{online=connection.getDefaultNetSync().netId>0;}catch(error){}
    const update=readerCssUpdate(timestamp,Date.now(),online,READER_CSS_BASE_URL);
    if(update.changed)await this.file.write(JSON.stringify({timestamp:update.timestamp}));
    return update.url;
  }
}
