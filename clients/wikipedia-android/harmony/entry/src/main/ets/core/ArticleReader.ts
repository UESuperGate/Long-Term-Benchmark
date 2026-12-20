import { ArticleDocument, PageRef } from './WikiModel';
import { WikiNetworkError } from './MediaWiki';
export interface ArticleSource {article(page:PageRef):Promise<ArticleDocument>;}
export interface ArticleCache {document(page:PageRef):Promise<ArticleDocument|null>;}
export interface ArticleRead {document:ArticleDocument;offline:boolean;}
// The pinned Android OfflineCacheInterceptor first executes the network request.
// A saved version is a fallback for transport failure, not a permanent pin.
export async function readArticle(page:PageRef,source:ArticleSource,cache:ArticleCache):Promise<ArticleRead>{
 try{return {document:await source.article(page),offline:false};}
 catch(error){
  if(!(error instanceof WikiNetworkError))throw error as Error;
  const saved=await cache.document(page);
  if(!saved)throw error as Error;
  return {document:saved,offline:true};
 }
}
