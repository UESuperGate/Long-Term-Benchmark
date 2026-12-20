import { CloudAuthentication, CloudAuthTransport } from './CloudAuthentication';
import { HttpReply } from './WordPress';

// Account-bound WP.com REST dispatch. Request retries must remain an explicit
// caller action: a write must never be replayed against a newly signed-in account.
export class CloudRest {
  private origin:string;
  private identityVersion:number=-1;
  private identityId:string='';
  constructor(private authentication:CloudAuthentication,private transport:CloudAuthTransport,apiOrigin:string='https://public-api.wordpress.com') {
    this.origin=apiOrigin.replace(/\/+$/,'');
    if(!/^https?:\/\/[^\s/?#@\\]+$/.test(this.origin))throw new Error('Invalid WordPress.com API origin');
  }
  checkContext(account:string,siteId:string):void {
    const current=this.authentication.snapshot();
    if(current.phase!=='authenticated'||this.accountKey()!==account)throw new Error('The statistics account changed');
  }
  bindAccountIdentity(id:string):void {
    this.authentication.accessToken();
    if(!/^\d+$/.test(id)||Number(id)<=0)throw new Error('Invalid cloud account identifier');
    this.identityId=id;this.identityVersion=this.authentication.sessionVersion();
  }
  accountKey():string {
    const current=this.authentication.snapshot();
    return this.identityVersion===this.authentication.sessionVersion()?'id:'+this.identityId:'login:'+current.username;
  }
  async request(path:string,method:string='GET',body?:string):Promise<HttpReply> {
    const pathname=decodeURIComponent(path.split('?')[0]);
    if(!path.startsWith('/rest/')||/[\\#\s\u0000-\u001f]/.test(path)||pathname.split('/').some((part:string)=>part==='.'||part==='..'))throw new Error('Invalid WordPress.com API path');
    const version=this.authentication.sessionVersion();
    const token=this.authentication.accessToken();
    const headers:Record<string,string>={'Authorization':'Bearer '+token,'Accept':'application/json'};
    if(body!==undefined)headers['Content-Type']='application/json';
    const reply=await this.transport.exchange(this.origin+path,method,headers,body);
    if(version!==this.authentication.sessionVersion())throw new Error('The WordPress.com account changed');
    if(reply.status===401){
      let invalid=false;
      try{
        const error=JSON.parse(reply.body) as Record<string,string>;
        invalid=error['error']==='invalid_token'||error['error']==='authorization_required';
      }catch(error){}
      if(invalid){await this.authentication.logout();throw new Error('The WordPress.com session expired');}
    }
    return reply;
  }
  // Native WordPressHttp disables OS response caching. Forced statistics reads
  // already bypass the repository's freshness check; no invented server flag is sent.
  get(path:string,forced:boolean=false):Promise<HttpReply> {return this.request(path);}
}
