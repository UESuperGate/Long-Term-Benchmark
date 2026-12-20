import { HttpReply } from './WordPress';

// Explicit FluxC 2.53.0 / 2.55.1 password and token response boundaries.
export interface CloudAuthTransport { exchange(url:string,method:string,headers:Record<string,string>,body?:string):Promise<HttpReply>; }
export interface CloudTokenStorage { read():Promise<string>; write(value:string):Promise<void>; clear?():Promise<void>; }
export interface CloudAuthConfiguration { loginEndpoint:string; tokenEndpoint:string; clientId:string; clientSecret:string; protocol?:'fluxc-2.53.0'|'fluxc-2.55.1'; }
export type CloudAuthPhase='credentials'|'submitting'|'two_factor'|'authenticated'|'error';
export interface CloudAuthSnapshot { phase:CloudAuthPhase; username:string; errorCode:string; supportedAuthTypes:string[]; }
interface OAuthData { bearer_token?:string; user_id?:string|number; two_step_supported_auth_types?:string[]; }
interface OAuthReply { access_token?:string; data?:OAuthData; error?:string; blog_url?:string; blog_id?:string|number; scope?:string; token_type?:string; }
interface StoredCloudToken { schema:number; username:string; accessToken:string; }

function form(values:Record<string,string>):string {
  return Object.keys(values).map((key:string)=>encodeURIComponent(key)+'='+encodeURIComponent(values[key])).join('&');
}

export class CloudAuthentication {
  private phase:CloudAuthPhase='credentials';
  private username:string='';
  private password:string='';
  private token:string='';
  private errorCode:string='';
  private supportedAuthTypes:string[]=[];
  private generation:number=0;
  private writes:Promise<void>=Promise.resolve();
  constructor(private transport:CloudAuthTransport,private storage:CloudTokenStorage,private config:CloudAuthConfiguration){}
  snapshot():CloudAuthSnapshot {
    return {phase:this.phase,username:this.username,errorCode:this.errorCode,supportedAuthTypes:this.supportedAuthTypes.slice()};
  }
  sessionVersion():number {return this.generation;}
  private write(value:string):Promise<void> {
    const next=this.writes.catch(()=>{}).then(()=>this.storage.write(value));this.writes=next;return next;
  }
  async restore():Promise<CloudAuthSnapshot> {
    const generation=++this.generation,text=await this.storage.read();
    if(generation!==this.generation)throw new Error('Cloud authentication changed');
    if(!text||text==='null')return this.snapshot();
    const saved=JSON.parse(text) as StoredCloudToken;
    if(saved.schema!==1||typeof saved.username!=='string'||!saved.username.trim()||typeof saved.accessToken!=='string'||!saved.accessToken)throw new Error('Saved cloud session is invalid');
    this.username=saved.username;this.token=saved.accessToken;this.password='';this.phase='authenticated';this.errorCode='';
    return this.snapshot();
  }
  accessToken():string {
    if(this.phase!=='authenticated'||!this.token)throw new Error('Sign in to WordPress.com');
    return this.token;
  }
  async authenticate(username:string,password:string):Promise<CloudAuthSnapshot> {
    if(!username.trim()||!password)throw new Error('Enter your account and password');
    const generation=++this.generation;
    this.username=username;this.password=password;this.token='';this.supportedAuthTypes=[];
    const values:Record<string,string>={username,password,grant_type:'password',wpcom_supports_2fa:'true'};
    const legacy=this.config.protocol==='fluxc-2.53.0';
    if(!legacy)values['get_bearer_token']='true';
    return this.submit(generation,legacy?this.config.tokenEndpoint:this.config.loginEndpoint,values,true);
  }
  async submitTwoFactor(code:string,resendSMS:boolean=false):Promise<CloudAuthSnapshot> {
    if(this.phase!=='two_factor'||!this.password)throw new Error('No two-factor sign-in is pending');
    const values:Record<string,string>={username:this.username,password:this.password,grant_type:'password'};
    if(this.config.protocol==='fluxc-2.53.0'){
      if(code)values['wpcom_otp']=code;else values['wpcom_supports_2fa']='true';
    }else{values['get_bearer_token']='true';values['wpcom_otp']=code;}
    if(resendSMS&&!code)values['wpcom_resend_otp']='true';
    return this.submit(++this.generation,this.config.tokenEndpoint,values);
  }
  private async submit(generation:number,endpoint:string,values:Record<string,string>,clearStoredToken:boolean=false):Promise<CloudAuthSnapshot> {
    this.phase='submitting';this.errorCode='';
    values['client_id']=this.config.clientId;values['client_secret']=this.config.clientSecret;
    try {
      if(clearStoredToken){await this.write('null');if(generation!==this.generation)throw new Error('Cloud authentication changed');}
      const reply=await this.transport.exchange(endpoint,'POST',{'Content-Type':'application/x-www-form-urlencoded; charset=UTF-8'},form(values));
      if(generation!==this.generation)throw new Error('Cloud authentication changed');
      const result=JSON.parse(reply.body) as OAuthReply;
      if(reply.status<200||reply.status>=300){
        const code=typeof result.error==='string'?result.error:'http_'+reply.status;
        // Keep only fixed public error identifiers; remote error descriptions can contain secrets.
        this.errorCode=['needs_2fa','invalid_otp','invalid_request','invalid_grant','invalid_client'].includes(code)?code:'authentication_failed';
        this.phase=this.errorCode==='needs_2fa'||this.errorCode==='invalid_otp'?'two_factor':'error';
        // Login1.6.0's original Login2FaFragment always presents its SMS action;
        // the legacy error response does not carry final's supported-type list.
        if(this.phase==='two_factor'&&this.config.protocol==='fluxc-2.53.0')this.supportedAuthTypes=['authenticator','sms'];
        if(this.phase==='error')this.password='';
        return this.snapshot();
      }
      const legacy=this.config.protocol==='fluxc-2.53.0';
      if(legacy&&(typeof result.access_token!=='string'||typeof result.blog_url!=='string'||
        (typeof result.blog_id!=='string'&&typeof result.blog_id!=='number')||typeof result.scope!=='string'||typeof result.token_type!=='string'))throw new Error('Invalid legacy token response');
      const token=legacy?result.access_token:result.data?result.data.bearer_token:result.access_token;
      if(typeof token==='string'&&token){
        const saved:StoredCloudToken={schema:1,username:this.username,accessToken:token};
        await this.write(JSON.stringify(saved));
        if(generation!==this.generation)throw new Error('Cloud authentication changed');
        this.token=token;this.password='';this.phase='authenticated';this.supportedAuthTypes=[];
      }else {
        const challenge=result.data;
        if(!challenge||challenge.user_id===undefined||!Array.isArray(challenge.two_step_supported_auth_types)||!challenge.two_step_supported_auth_types.length||challenge.two_step_supported_auth_types.some((value:string)=>typeof value!=='string'))throw new Error('Invalid cloud authentication response');
        this.supportedAuthTypes=challenge.two_step_supported_auth_types.slice();this.phase='two_factor';
      }
      return this.snapshot();
    }catch(error){
      if(generation===this.generation){this.errorCode='authentication_failed';this.phase='error';this.password='';this.token='';}
      throw new Error(generation===this.generation?'Cloud sign-in failed':'Cloud authentication changed');
    }
  }
  async logout():Promise<void> {
    ++this.generation;this.username='';this.password='';this.token='';this.errorCode='';this.supportedAuthTypes=[];this.phase='credentials';
    const next=this.writes.catch(()=>{}).then(async()=>{
      if(this.storage.clear)await this.storage.clear();else await this.storage.write('null');
    });
    this.writes=next;await next;
  }
}
