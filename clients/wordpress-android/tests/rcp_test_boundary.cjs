"use strict";
// Test-only OS seam. Keeps all production request/redirect/body logic intact.
const assert=require('node:assert/strict');
function rcpBoundary(native){return {rcp:{
 Request:class Request {constructor(url,method='GET',headers={},content){Object.assign(this,{url,method,headers,content});}},
 createSession(configuration){
  assert.equal(configuration.requestConfiguration.transfer.autoRedirect,false);
  let cancelled=false;
  return {
   async fetch(request){
    const response=await native.createHttp().request(request.url,{method:request.method,header:request.headers,
      extraData:request.content,maxRedirects:0,usingCache:false});
    const parts=response.rawChunks||[Buffer.from(response.result||'','utf8')];
    for(const part of parts){
     const bytes=Buffer.from(part),buffer=bytes.buffer.slice(bytes.byteOffset,bytes.byteOffset+bytes.byteLength);
     configuration.requestConfiguration.tracing.httpEventsHandler.onDataReceive(buffer,request);
     if(cancelled)throw new Error('OS request cancelled');
    }
    return {statusCode:response.responseCode,headers:response.header||{}};
   },
   cancel(){cancelled=true;},close(){},
  };
 }
}};}
const utilBoundary={default:{TextDecoder:{create:(encoding,options)=>({decodeToString:bytes=>new TextDecoder(encoding,options).decode(bytes)})}}};
module.exports={rcpBoundary,utilBoundary};
