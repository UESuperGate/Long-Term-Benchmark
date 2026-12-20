import { HttpReply } from '../core/WordPress';
import { CloudAuthentication } from '../core/CloudAuthentication';
import { CloudRest } from '../core/CloudRest';
import { ReaderFeedTransport } from '../core/ReaderFeedRepository';
import { WordPressHttp } from './WordPressHttp';

// Reader is also available without a WP.com access token. Never obtain one
// from self-hosted credentials or add an unconditional sign-in gate here.
export class NativeReaderFeedHttp implements ReaderFeedTransport {
  private authentication:CloudAuthentication;
  private api:CloudRest;
  private origin:string;
  private http:WordPressHttp=new WordPressHttp();
  constructor(authentication:CloudAuthentication,api:CloudRest,origin:string){
    this.authentication=authentication;this.api=api;this.origin=origin.replace(/\/+$/,'');
    if(!/^https?:\/\/[^\s/?#@\\]+$/.test(this.origin))throw new Error('Invalid WordPress.com API origin');
  }
  accountKey():string {return this.authentication.snapshot().phase==='authenticated'?this.api.accountKey():'guest:'+this.authentication.sessionVersion();}
  checkContext(account:string):void {if(account!==this.accountKey())throw new Error('The Reader account changed');}
  async request(path:string,method:string,body?:string):Promise<HttpReply>{
    if(method==='GET')return this.get(path);
    if(this.authentication.snapshot().phase!=='authenticated')throw new Error('Sign in to update this post');
    return this.api.request(path,method,body);
  }
  async get(path:string):Promise<HttpReply>{
    const account=this.accountKey(),version=this.authentication.sessionVersion();
    // Feed URLs remain relative API paths even when server menu endpoints
    // contain a full historical API URL. No request can target its authority.
    if(!path.startsWith('/rest/')||/[\\#\s\u0000-\u001f]/.test(path)||decodeURIComponent(path.split('?')[0]).split('/').some((part:string)=>part==='.'||part==='..'))throw new Error('Invalid Reader API path');
    const authenticated=this.authentication.snapshot().phase==='authenticated';
    const reply=authenticated?await this.api.get(path):await this.http.exchange(this.origin+path,'GET',{'Accept':'application/json'});
    if(version!==this.authentication.sessionVersion())throw new Error('The Reader account changed');
    this.checkContext(account);return reply;
  }
}
