import common from '@ohos.app.ability.common';
import relationalStore from '@ohos.data.relationalStore';
import { ReaderCacheKind, ReaderCacheStorage } from '../core/ReaderStorage';
import { ReaderPostAddress } from '../core/ReaderPost';
import { ReaderFeedStorage } from '../core/ReaderFeedRepository';
import { ReaderMenuStorage } from '../core/ReaderMenu';

// Real OS relational database. Full Reader documents are retained, partitioned
// by authenticated account/site/post; comments retain their complete raw JSON.
export class NativeReaderStore implements ReaderCacheStorage, ReaderFeedStorage, ReaderMenuStorage {
  private ready:Promise<relationalStore.RdbStore>;
  private writes:Promise<void>=Promise.resolve();
  constructor(context:common.UIAbilityContext){this.ready=this.open(context);this.ready.catch(()=>{});}
  private async open(context:common.UIAbilityContext):Promise<relationalStore.RdbStore> {
    const store=await relationalStore.getRdbStore(context,{name:'wordpress-reader.db',securityLevel:relationalStore.SecurityLevel.S1});
    await store.executeSql('CREATE TABLE IF NOT EXISTS reader_cache (kind TEXT NOT NULL, account TEXT NOT NULL, site TEXT NOT NULL, post TEXT NOT NULL, value TEXT NOT NULL, PRIMARY KEY(kind,account,site,post))');
    return store;
  }
  async read(kind:ReaderCacheKind,account:string,address:ReaderPostAddress):Promise<string>{
    await this.writes.catch(()=>{});const store=await this.ready;
    const site=address.feedId?'feed:'+address.feedId:address.siteId,post=address.feedItemId||address.postId;
    const result=await store.querySql('SELECT value FROM reader_cache WHERE kind=? AND account=? AND site=? AND post=?',[kind,account,site,post]);
    try{return result.goToFirstRow()?result.getString(0):'';}finally{result.close();}
  }
  async write(kind:ReaderCacheKind,account:string,address:ReaderPostAddress,value:string):Promise<void>{
    const operation=this.writes.catch(()=>{}).then(async()=>{const store=await this.ready;
      const site=address.feedId?'feed:'+address.feedId:address.siteId,post=address.feedItemId||address.postId;
      await store.executeSql('INSERT OR REPLACE INTO reader_cache(kind,account,site,post,value) VALUES(?,?,?,?,?)',[kind,account,site,post,value]);});
    this.writes=operation;await operation;
  }
  readFeed(account:string):Promise<string>{return this.read('feed',account,{siteId:'',postId:''});}
  writeFeed(account:string,value:string):Promise<void>{return this.write('feed',account,{siteId:'',postId:''},value);}
  readMenu(account:string):Promise<string>{return this.read('menu',account,{siteId:'',postId:''});}
  writeMenu(account:string,value:string):Promise<void>{return this.write('menu',account,{siteId:'',postId:''},value);}
  async rowCount():Promise<number>{
    await this.writes.catch(()=>{});const store=await this.ready;
    const result=await store.querySql('SELECT COUNT(*) FROM reader_cache');
    try{if(!result.goToFirstRow())throw new Error('Reader cache count is missing');return result.getLong(0);}finally{result.close();}
  }
  async clear():Promise<void>{const operation=this.writes.catch(()=>{}).then(async()=>{const store=await this.ready;await store.executeSql('DELETE FROM reader_cache');});this.writes=operation;await operation;}
}
