import fs from '@ohos.file.fs';
import crypto from '@ohos.security.cryptoFramework';
import util from '@ohos.util';

interface MediaManifest { sha256:string; size:number; identity:string; }
class InvalidCachedMedia extends Error {
  constructor(){super('Invalid cached attachment contents');}
}

// Stable event identities scope files to the current SDK store. A persisted
// file is reusable only when its complete bytes still match its manifest.
export class MediaCache {
  private static pending:Map<string,Promise<string>>=new Map();
  private static async sha(bytes:Uint8Array):Promise<string> {
    const digest=crypto.createMd('SHA256');await digest.update({data:bytes});
    const result=await digest.digest();let value='';result.data.forEach((byte:number)=>value+=byte.toString(16).padStart(2,'0'));return value;
  }
  private static async inspect(path:string,identity:string):Promise<MediaManifest> {
    const file=fs.openSync(path,fs.OpenMode.READ_ONLY);
    try {
      const size=fs.statSync(file.fd).size;
      if(!Number.isInteger(size)||size<1||size>16*1024*1024)throw new InvalidCachedMedia();
      const digest=crypto.createMd('SHA256');let position:number=0;
      while(position<size){
        const chunk=new ArrayBuffer(Math.min(65536,size-position));const count=fs.readSync(file.fd,chunk,{length:chunk.byteLength});
        if(count<1||count>chunk.byteLength)throw new InvalidCachedMedia();
        await digest.update({data:new Uint8Array(chunk,0,count)});position+=count;
      }
      if(fs.statSync(file.fd).size!==size)throw new InvalidCachedMedia();
      const result=await digest.digest();let sha='';result.data.forEach((byte:number)=>sha+=byte.toString(16).padStart(2,'0'));
      return {sha256:sha,size:size,identity:identity};
    } finally { fs.closeSync(file); }
  }
  private static async load(directory:string,identity:string,filename:string,download:(filename:string)=>Promise<string>):Promise<string> {
    const path=directory+'/'+filename;const metadata=path+'.json';
    if(fs.accessSync(path)&&fs.accessSync(metadata)){
      const raw=fs.readTextSync(metadata);let known:MediaManifest|undefined=undefined;
      try { known=JSON.parse(raw) as MediaManifest; } catch(_error) { known=undefined; }
      if(known&&typeof known.sha256==='string'&&/^[a-f0-9]{64}$/.test(known.sha256)&&known.identity===identity&&Number.isInteger(known.size)&&known.size>0&&known.size<=16*1024*1024){
        let actual:MediaManifest|undefined=undefined;
        try { actual=await MediaCache.inspect(path,identity); }
        catch(error) { if(!(error instanceof InvalidCachedMedia))throw error as Error; }
        if(actual&&actual.sha256===known.sha256&&actual.size===known.size)return path;
      }
    }
    const returned=await download(filename);
    if(returned!==path)throw new Error('SDK persisted media outside its requested cache path');
    const actual=await MediaCache.inspect(path,identity);const temporary=metadata+'.tmp';
    try {
      const file=fs.openSync(temporary,fs.OpenMode.CREATE|fs.OpenMode.READ_WRITE|fs.OpenMode.TRUNC);
      try {
        const bytes=new util.TextEncoder().encodeInto(JSON.stringify(actual));
        let position:number=0;
        while(position<bytes.length){
          const rest=bytes.buffer.slice(bytes.byteOffset+position,bytes.byteOffset+bytes.byteLength);
          const count=fs.writeSync(file.fd,rest);if(count<1||count>rest.byteLength)throw new Error('Unable to persist the attachment manifest');position+=count;
        }
        fs.fsyncSync(file.fd);
      } finally { fs.closeSync(file); }
      if(fs.accessSync(metadata))fs.unlinkSync(metadata);
      fs.renameSync(temporary,metadata);
    } finally { if(fs.accessSync(temporary))fs.unlinkSync(temporary); }
    return path;
  }
  static async resolve(directory:string,store:string,eventId:string,download:(filename:string)=>Promise<string>):Promise<string> {
    if(!directory.startsWith('/')||!eventId.startsWith('$'))throw new Error('A stable Matrix event and media directory are required');
    const identity=await MediaCache.sha(new util.TextEncoder().encodeInto(store+'\n'+eventId));
    const filename='matrix-recv-'+identity;const key=directory+'/'+filename;
    const existing=MediaCache.pending.get(key);if(existing)return existing;
    const result=MediaCache.load(directory,identity,filename,download);MediaCache.pending.set(key,result);
    try { return await result; } finally { MediaCache.pending.delete(key); }
  }
}
