import { rcp } from '@kit.RemoteCommunicationKit';
import util from '@ohos.util';
import { HttpReply } from '../core/WordPress';
import { RequestLifetime } from '../core/RequestLifetime';
import { RcpConnectionOptions } from '../core/ReaderMediaConnection';

// One OS dispatch only: redirect policy and account/cookie context stay in
// WordPressHttp. This helper never falls back by repeating a failed request.
// Native RCP first-response calibration: four real302/303/307/308 cases.
// Streaming/size handling remains covered independently by transport tests.
export interface RcpByteReply {status:number;body:Uint8Array;headers:Record<string,string>;location:string;cookies:string[];}
export async function rcpHttpNoRedirectBytes(url:string,method:string,headers:Record<string,string>,
  body:string|undefined,maxLimit:number,connectMs:number=20000,transferMs:number=60000,lifetime?:RequestLifetime,connection?:RcpConnectionOptions):Promise<RcpByteReply> {
  if(lifetime)lifetime.check();
  const chunks:Uint8Array[]=[];
  let length=0;
  let exceeded=false;
  const configuration:rcp.Configuration={
    transfer:{autoRedirect:false,timeout:{connectMs,transferMs}},
    tracing:{httpEventsHandler:{onDataReceive:(data:ArrayBuffer,request?:rcp.Request):number=>{
      length+=data.byteLength;
      if(length>maxLimit){exceeded=true;session.cancel(request);return 0;}
      chunks.push(new Uint8Array(data));return data.byteLength;
    }}}
  };
  if(connection){
    configuration.proxy={url:connection.proxyUrl,createTunnel:'auto'};
    configuration.security={remoteValidation:{content:connection.certificateAuthorityPem}};
  }
  const session:rcp.Session=rcp.createSession({requestConfiguration:configuration});
  let detach:()=>void=()=>{};
  try {
    const request=new rcp.Request(url,method,headers,body);
    if(lifetime)detach=lifetime.attach(()=>session.cancel(request));
    const result=await session.fetch(request);
    if(exceeded)throw new Error('WordPress HTTP response exceeds its size limit');
    const bytes=new Uint8Array(length);
    let offset=0;
    chunks.forEach((chunk:Uint8Array)=>{bytes.set(chunk,offset);offset+=chunk.length;});
    const normalized:Record<string,string>=new Object() as Record<string,string>;
    const cookies:string[]=[];
    const nativeHeaders=result.headers as Record<string,string|string[]>;
    Object.keys(nativeHeaders).forEach((name:string)=>{
      const value=nativeHeaders[name];
      const values:string[]=Array.isArray(value)?value as string[]:[value as string];
      normalized[name]=values.join(', ');
      if(name.toLowerCase()==='set-cookie')values.forEach((cookie:string)=>cookies.push(cookie));
    });
    const location=Object.keys(normalized).find((name:string)=>name.toLowerCase()==='location');
    return {status:result.statusCode,
      body:bytes,
      headers:normalized,location:location?normalized[location]:'',cookies};
  }catch(error){
    if(exceeded)throw new Error('WordPress HTTP response exceeds its size limit');
    throw error as Error;
  }finally{detach();session.close();}
}

export async function rcpHttpNoRedirect(url:string,method:string,headers:Record<string,string>,
  body:string|undefined,maxLimit:number):Promise<HttpReply> {
  const reply=await rcpHttpNoRedirectBytes(url,method,headers,body,maxLimit);
  return {status:reply.status,body:util.TextDecoder.create('utf-8',{ignoreBOM:true}).decodeToString(reply.body),
    headers:reply.headers,location:reply.location,cookies:reply.cookies};
}
