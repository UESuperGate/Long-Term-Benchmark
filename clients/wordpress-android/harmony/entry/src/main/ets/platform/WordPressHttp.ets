import { HttpReply, HttpTransport } from '../core/WordPress';
import { RestTransport, mergeCookies } from '../core/SiteRest';
import { checkedHttpRedirect, redirectedHttpMethod, sameHttpOrigin } from '../core/HttpRedirect';
import { rcpHttpNoRedirect } from './RcpHttp';

function emptyStringMap():Record<string,string> {
  return new Object() as Record<string,string>;
}
function withoutHeaders(headers:Record<string,string>,excluded:string[]):Record<string,string> {
  const result=emptyStringMap();
  Object.keys(headers).forEach((name:string)=>{if(!excluded.includes(name.toLowerCase()))result[name]=headers[name];});
  return result;
}
export class WordPressHttp implements HttpTransport, RestTransport {
  async get(url:string):Promise<HttpReply> {
    const headers=emptyStringMap();headers['User-Agent']='WordPressHarmony/23.6 (Long-Term-Benchmark migration)';
    return this.exchange(url,'GET',headers);
  }
  async request(url:string,body:string):Promise<HttpReply> {
    const headers=emptyStringMap();headers['Content-Type']='text/xml; charset=UTF-8';headers['User-Agent']='WordPressHarmony/23.6 (Long-Term-Benchmark migration)';
    return this.exchange(url,'POST',headers,body);
  }
  async exchange(url:string,method:string,headers:Record<string,string>,body?:string):Promise<HttpReply> {
    let target=url;
    let currentMethod=method.toUpperCase();
    if(!['GET','HEAD','POST','PATCH','PUT','DELETE'].includes(currentMethod))throw new Error('Unsupported HTTP method');
    let currentBody=body;
    let cookie=headers['Cookie']||headers['cookie']||'';
    let currentHeaders=withoutHeaders(headers,['cookie']);
    for(let hop=0;hop<21;hop++){
      const nextHeaders=withoutHeaders(currentHeaders,['cookie']);
      if(cookie)nextHeaders['Cookie']=cookie;
      if(currentMethod==='PATCH')nextHeaders['X-HTTP-Method-Override']='PATCH';
      // RCP returns the actual first response when autoRedirect=false. A failed
      // dispatch propagates; it is never repeated to work around opaque3xx.
      const reply=await rcpHttpNoRedirect(target,currentMethod==='PATCH'?'POST':currentMethod,nextHeaders,
        currentBody,method.toUpperCase()==='GET'||hop>0?8*1024*1024:64*1024*1024);
      cookie=mergeCookies(cookie,reply.cookies||[]);
      reply.cookies=cookie?cookie.split('; ').map((part:string)=>part):[];
      if([300,301,302,303,307,308].includes(reply.status)&&reply.location){
        const next=checkedHttpRedirect(url,target,reply.location);
        if(!next)return reply;
        const redirected=redirectedHttpMethod(reply.status,currentMethod);
        if(redirected==='GET'||redirected==='HEAD'){
          currentBody=undefined;
          if(currentMethod!=='GET'&&currentMethod!=='HEAD'){
            currentHeaders=withoutHeaders(currentHeaders,['content-type','content-length','transfer-encoding','x-http-method-override']);
          }
        }
        if(!sameHttpOrigin(target,next)){
          cookie='';
          currentHeaders=withoutHeaders(currentHeaders,['authorization','proxy-authorization','cookie','x-wp-nonce','host']);
        }
        currentMethod=redirected;target=next;continue;
      }
      return reply;
    }
    throw new Error('Too many WordPress redirects');
  }
}
