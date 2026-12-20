import { HttpReply } from './WordPress';

// The core WordPress rest_route query endpoint works with or without pretty
// permalinks. Keep the editor bridge bound to the selected site's installation.
export function siteRestUrl(site:string,path:string='',absolute:string=''):string {
  const base=site.replace(/\/+$/,'')+'/';
  if(!/^https?:\/\/[^\s\/?#@]+(?:\/[^\s?#]*)?\/$/.test(base))throw new Error('Invalid site address');
  let route=path;
  if(!route){
    if(absolute.startsWith(base+'wp-json/'))route='/'+absolute.substring((base+'wp-json/').length);
    else {
      const prefix=[base+'index.php?rest_route=',base+'?rest_route='].find(value=>absolute.startsWith(value));
      if(!prefix)throw new Error('The editor requested an invalid site address');
      const value=absolute.substring(prefix.length),at=value.indexOf('&');
      route=decodeURIComponent(at<0?value:value.substring(0,at))+(at<0?'':'?'+value.substring(at+1));
    }
  }
  const split=route.indexOf('?'),pathname=decodeURIComponent(split<0?route:route.substring(0,split)),query=split<0?'':route.substring(split+1);
  if(!pathname.startsWith('/')||pathname.startsWith('//')||pathname.split('/').some(value=>value==='.'||value==='..')||/[\\#?\u0000-\u001f]/.test(pathname)||/[#\u0000-\u001f]/.test(query))throw new Error('Invalid REST path');
  return base+'index.php?rest_route='+encodeURIComponent(pathname)+(query?'&'+query:'');
}

export interface RestSession {site:string;username:string;nonce:string;cookie:string;authorization?:string;}
export interface RestRequestOptions {method?:string;body?:string;headers?:Record<string,string>;}
export interface RestTransport {
  exchange(url:string,method:string,headers:Record<string,string>,body?:string):Promise<HttpReply>;
}
function base64Encode(value:string):string {
  const chars='ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/';
  // OkHttp Credentials.basic uses ISO-8859-1 by default. Java replaces an
  // unmappable Unicode character with '?'; truncating its UTF-16 code unit
  // would send different credentials (and two bytes for a surrogate pair).
  const bytes:number[]=[];
  for(let i=0;i<value.length;i++){
    const code=value.charCodeAt(i);
    if(code<=255)bytes.push(code);
    else{
      bytes.push(63);
      const next=i+1<value.length?value.charCodeAt(i+1):0;
      if(code>=0xd800&&code<=0xdbff&&next>=0xdc00&&next<=0xdfff)i++;
    }
  }
  let out='';
  for(let i=0;i<bytes.length;i+=3){
    const a=bytes[i],b=i+1<bytes.length?bytes[i+1]:0,c=i+2<bytes.length?bytes[i+2]:0,n=(a<<16)|(b<<8)|c;
    out+=chars[(n>>18)&63]+chars[(n>>12)&63]+(i+1<bytes.length?chars[(n>>6)&63]:'=')+(i+2<bytes.length?chars[n&63]:'=');
  }
  return out;
}
export function basicAuthorization(username:string,password:string):string {return 'Basic '+base64Encode(username+':'+password);}
export function applicationPasswordSession(site:string,username:string,applicationPassword:string):RestSession {
  if(!username||!applicationPassword)throw new Error('Application password authentication requires a username and password');
  return {site:siteRoot(site),username,nonce:'',cookie:'',authorization:basicAuthorization(username,applicationPassword)};
}

function headerMap():Record<string,string> {return new Object() as Record<string,string>;}

export function siteRoot(site:string):string {
  const root=site.trim().replace(/\/+$/,'');
  if(!/^https?:\/\/[^\s\/?#@]+(?:\/[^\s#]*)?$/.test(root))throw new Error('Invalid site address');
  return root;
}

export function encodeForm(fields:Record<string,string>):string {
  return Object.keys(fields).map(key=>encodeURIComponent(key)+'='+encodeURIComponent(fields[key])).join('&');
}

export function mergeCookies(existing:string,setCookies:string[]=[]):string {
  const jar=headerMap();
  for(const part of existing.split(';')){
    const item=part.trim();if(!item)continue;const at=item.indexOf('=');if(at>0)jar[item.substring(0,at)]=item.substring(at+1);
  }
  for(const header of setCookies){
    const pair=header.split(';',1)[0].trim();const at=pair.indexOf('=');
    if(at>0){const name=pair.substring(0,at).trim();if(!/^(Expires|Max-Age|Domain|Path|Secure|HttpOnly|SameSite)$/i.test(name))jar[name]=pair.substring(at+1).trim();}
  }
  return Object.keys(jar).map(name=>name+'='+jar[name]).join('; ');
}

function headerValue(headers:Record<string,string>|undefined,name:string):string {
  if(!headers)return '';
  const key=Object.keys(headers).find(item=>item.toLowerCase()===name.toLowerCase());
  return key?headers[key]:'';
}

function setCookieValues(reply:HttpReply):string[] {
  if(reply.cookies&&reply.cookies.length)return reply.cookies;
  const raw=headerValue(reply.headers,'set-cookie');
  return raw?raw.split(/,(?=[^;]+?=)/).map(value=>value.trim()).filter(Boolean):[];
}

function isRedirect(status:number):boolean {return status>=300&&status<400;}
function isNonce(value:string):boolean {return /^[0-9a-zA-Z]{2,}$/.test(value.trim());}

// FluxC NonceRestClient: wp-login.php → redirect → admin-ajax.php?action=rest-nonce.
export async function requestRestNonce(transport:RestTransport,site:string,username:string,password:string):Promise<RestSession> {
  if(!username||!password)throw new Error('Enter your username and password');
  const root=siteRoot(site);
  const loginUrl=root+'/wp-login.php';
  const redirectUrl=root+'/wp-admin/admin-ajax.php?action=rest-nonce';
  let cookie='';
  const loginHeaders=headerMap();loginHeaders['Content-Type']='application/x-www-form-urlencoded; charset=UTF-8';loginHeaders['User-Agent']='WordPressHarmony/23.6 (Long-Term-Benchmark migration)';
  const form=headerMap();form['log']=username;form['pwd']=password;form['redirect_to']=redirectUrl;
  const login=await transport.exchange(loginUrl,'POST',loginHeaders,encodeForm(form));
  cookie=mergeCookies(cookie,setCookieValues(login));
  // Ohos may auto-follow wp-login → rest-nonce; accept the nonce body when cookies are present.
  if(login.status>=200&&login.status<300&&isNonce(login.body.trim())&&/wordpress_logged_in/i.test(cookie)){
    const session:RestSession={site:root,username:username,nonce:login.body.trim(),cookie:cookie};
    return session;
  }
  if(!isRedirect(login.status)){
    if(login.status>=200&&login.status<300&&/<div[^>]*id="login_error"/i.test(login.body))throw new Error('WordPress refused these credentials for REST authentication');
    throw new Error('WordPress login did not redirect for a REST nonce');
  }
  let next=login.location||redirectUrl;
  if(!/^https?:\/\//i.test(next))next=root+(next.startsWith('/')?next:'/'+next);
  if(!next.startsWith(root+'/'))throw new Error('WordPress login redirected outside the selected site');
  const nonceHeaders=headerMap();nonceHeaders['Cookie']=cookie;nonceHeaders['User-Agent']='WordPressHarmony/23.6 (Long-Term-Benchmark migration)';
  const nonceReply=await transport.exchange(next,'GET',nonceHeaders);
  cookie=mergeCookies(cookie,setCookieValues(nonceReply));
  if(nonceReply.status<200||nonceReply.status>=300)throw new Error('WordPress REST nonce request failed: HTTP '+nonceReply.status);
  const nonce=nonceReply.body.trim();
  if(!isNonce(nonce))throw new Error('WordPress returned an invalid REST nonce');
  if(!/wordpress_logged_in/i.test(cookie))throw new Error('WordPress login did not establish an authenticated cookie');
  const session:RestSession={site:root,username:username,nonce:nonce,cookie:cookie};
  return session;
}

export async function authenticatedSiteRest(transport:RestTransport,session:RestSession,path:string,options:RestRequestOptions={}):Promise<HttpReply> {
  const method=(options.method||'GET').toUpperCase();
  if(!['GET','POST','PUT','PATCH','DELETE'].includes(method))throw new Error('Unsupported REST method');
  const headers=headerMap();
  headers['User-Agent']='WordPressHarmony/23.6 (Long-Term-Benchmark migration)';
  if(session.authorization)headers['Authorization']=session.authorization;
  else {
    if(!session.nonce||!session.cookie)throw new Error('REST session is missing cookie authentication');
    headers['Cookie']=session.cookie;headers['X-WP-Nonce']=session.nonce;
  }
  if(options.headers){
    const names=Object.keys(options.headers);
    for(let index=0;index<names.length;index++)headers[names[index]]=options.headers[names[index]];
  }
  if(options.body!==undefined&&!Object.keys(headers).some(name=>name.toLowerCase()==='content-type'))headers['Content-Type']='application/json; charset=UTF-8';
  const reply=await transport.exchange(siteRestUrl(session.site,path),method,headers,options.body);
  if(!session.authorization&&reply.cookies&&reply.cookies.length)session.cookie=mergeCookies(session.cookie,reply.cookies);
  return reply;
}
