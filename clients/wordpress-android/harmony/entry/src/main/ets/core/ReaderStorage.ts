import { ReaderPostAddress } from './ReaderPost';
export type ReaderCacheKind='post'|'comments'|'feed'|'menu';
export interface ReaderCacheStorage {
  read(kind:ReaderCacheKind,account:string,address:ReaderPostAddress):Promise<string>;
  write(kind:ReaderCacheKind,account:string,address:ReaderPostAddress,value:string):Promise<void>;
  clear():Promise<void>;
}
