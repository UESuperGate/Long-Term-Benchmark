import { CloudAuthentication } from '../core/CloudAuthentication';
import { ReaderPostDocument } from '../core/ReaderPost';
import { readerPrivateImage } from '../core/ReaderMedia';
import { checkedHttpRedirect, sameHttpOrigin } from '../core/HttpRedirect';
import { rcpHttpNoRedirectBytes, RcpByteReply } from './RcpHttp';
import { RcpConnectionOptions } from '../core/ReaderMediaConnection';
import { RequestLifetime } from '../core/RequestLifetime';

export class NativeReaderImages {
  private generation:number=0;
  private lifetime:RequestLifetime=new RequestLifetime();
  private authentication:CloudAuthentication;
  private cookieFor:(url:string)=>string;
  private connectionFor:(url:string)=>RcpConnectionOptions|undefined;
  constructor(authentication:CloudAuthentication,cookieFor:(url:string)=>string,connectionFor:(url:string)=>RcpConnectionOptions|undefined=()=>undefined){
    this.authentication=authentication;this.cookieFor=cookieFor;this.connectionFor=connectionFor;
  }
  cancel():void{this.generation++;this.lifetime.cancel();this.lifetime=new RequestLifetime();}
  eligible(post:ReaderPostDocument,url:string):boolean{
    return readerPrivateImage(url,post.privateSite,post.siteUrl.startsWith('https:'),this.authentication.snapshot().phase==='authenticated').attachBearer;
  }
  private check(generation:number,version:number):void{
    if(generation!==this.generation||version!==this.authentication.sessionVersion())throw new Error('The Reader image session changed');
  }
  private async get(url:string,authorization:string,generation:number,version:number,lifetime:RequestLifetime):Promise<RcpByteReply>{
    let target=url,auth=authorization;
    for(let hop=0;hop<21;hop++){
      this.check(generation,version);
      const headers:Record<string,string>={'User-Agent':'WordPressHarmony Reader','Connection':'Keep-Alive'};
      if(auth)headers['Authorization']=auth;
      else {const cookie=this.cookieFor(target);if(cookie)headers['Cookie']=cookie;}
      const reply=await rcpHttpNoRedirectBytes(target,'GET',headers,undefined,Number.MAX_SAFE_INTEGER,30000,30000,lifetime,this.connectionFor(target));
      this.check(generation,version);
      if([300,301,302,303,307,308].includes(reply.status)&&reply.location){
        const next=checkedHttpRedirect(url,target,reply.location);if(!next)throw new Error('Invalid Reader image redirect');
        if(!sameHttpOrigin(target,next))auth='';target=next;continue;
      }
      if(reply.status<200||reply.status>=300)throw new Error('Could not load Reader image');
      return reply;
    }
    throw new Error('Too many Reader image redirects');
  }
  async fetch(post:ReaderPostDocument,url:string):Promise<RcpByteReply>{
    const token=this.authentication.accessToken(),version=this.authentication.sessionVersion(),generation=this.generation;
    const lifetime=this.lifetime;
    const request=readerPrivateImage(url,post.privateSite,post.siteUrl.startsWith('https:'),!!token);
    if(!request.attachBearer)throw new Error('This image uses the normal Web request');
    try{return await this.get(request.requestedUrl,'Bearer '+token,generation,version,lifetime);}
    catch(error){
      this.check(generation,version);
      // Original failed authenticated interception falls back to the normal
      // Web GET. Preserve that read fallback and the Web cookie selection.
      return this.get(url,'',generation,version,lifetime);
    }
  }
}
