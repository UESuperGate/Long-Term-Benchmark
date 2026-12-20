// Adapted from the audited shared Wikipedia AES-GCM/Asset storage; independent WordPress keys.
import fs from '@ohos.file.fs';
import crypto from '@ohos.security.cryptoFramework';
import util from '@ohos.util';
import asset from '@ohos.security.asset';
import { BusinessError } from '@ohos.base';

function atomicWrite(path: string, value: string): void {
  const file = fs.openSync(path + '.tmp', fs.OpenMode.READ_WRITE | fs.OpenMode.CREATE | fs.OpenMode.TRUNC);
  try {
    const bytes=new util.TextEncoder().encodeInto(value);let offset=0;
    while(offset<bytes.length){const count=fs.writeSync(file.fd,bytes.slice(offset).buffer);if(count<=0)throw new Error('Storage write was incomplete');offset+=count;}
    fs.fsyncSync(file.fd);
  } finally { fs.closeSync(file); }
  fs.renameSync(path + '.tmp', path);
}

interface EncryptedSession {schema:number;iv:string;ciphertext:string;}
export class SecureCredentials {
  private directory:string='';
  private purpose:string;
  constructor(purpose:string='credentials'){if(!/^[a-z0-9-]+$/.test(purpose))throw new Error('Invalid secure storage purpose');this.purpose=purpose;}
  private alias(suffix:string):string {return 'wordpress.'+this.purpose+'.'+suffix;}
  configure(directory:string):void {if(!directory)throw new Error('Session storage directory is missing');this.directory=directory;}
  private path():string {if(!this.directory)throw new Error('Session storage has not been initialized');return this.directory+'/'+this.purpose+'-v2.enc';}
  private query(alias:string):asset.AssetMap {const result:asset.AssetMap=new Map();result.set(asset.Tag.ALIAS,new util.TextEncoder().encodeInto(alias));return result;}
  private async secret(alias:string):Promise<Uint8Array|null> {
    const query=this.query(alias);query.set(asset.Tag.RETURN_TYPE,asset.ReturnType.ALL);
    try{const rows=await asset.query(query);return rows.length?rows[0].get(asset.Tag.SECRET) as Uint8Array:null;}
    catch(error){if((error as BusinessError).code===24000002)return null;throw error as Error;}
  }
  private async key(create:boolean):Promise<crypto.SymKey|null> {
    let bytes=await this.secret(this.alias('key.v2'));
    if(!bytes){
      if(!create)return null;
      bytes=(await crypto.createRandom().generateRandom(32)).data;
      const attrs=this.query(this.alias('key.v2'));attrs.set(asset.Tag.SECRET,bytes);attrs.set(asset.Tag.ACCESSIBILITY,asset.Accessibility.DEVICE_FIRST_UNLOCKED);
      try{await asset.add(attrs);}catch(error){bytes.fill(0);throw error as Error;}
    }
    try{return await crypto.createSymKeyGenerator('AES256').convertKey({data:bytes});}finally{bytes.fill(0);}
  }
  async read():Promise<string> {
    const path=this.path();
    if(fs.accessSync(path)){
      const stored=JSON.parse(fs.readTextSync(path)) as EncryptedSession;
      if(stored.schema!==2)throw new Error('Encrypted session format is unsupported');
      const base64=new util.Base64Helper(),iv=base64.decodeSync(stored.iv),encrypted=base64.decodeSync(stored.ciphertext);
      if(iv.length!==12 || encrypted.length<16)throw new Error('Encrypted session is damaged');
      const params:crypto.GcmParamsSpec={algName:'GcmParamsSpec',iv:{data:iv},aad:{data:new util.TextEncoder().encodeInto(this.alias('v2'))},authTag:{data:encrypted.slice(-16)}};
      const key=await this.key(false);
      if(!key)return '';
      const cipher=crypto.createCipher('AES256|GCM');
      try{
        await cipher.init(crypto.CryptoMode.DECRYPT_MODE,key,params);
        const plain=await cipher.doFinal({data:encrypted.slice(0,-16)});
        try{return new util.TextDecoder('utf-8',{fatal:true}).decodeToString(plain.data);}finally{plain.data.fill(0);}
      }finally{key.clearMem();}
    }
    const previous=await this.secret(this.alias('v1'));if(!previous)return '';
    try{const text=new util.TextDecoder().decodeToString(previous);await this.write(text);return text;}finally{previous.fill(0);}
  }
  async write(value:string):Promise<void> {
    const path=this.path(),iv=(await crypto.createRandom().generateRandom(12)).data,plain=new util.TextEncoder().encodeInto(value);
    const params:crypto.GcmParamsSpec={algName:'GcmParamsSpec',iv:{data:iv},aad:{data:new util.TextEncoder().encodeInto(this.alias('v2'))},authTag:{data:new Uint8Array(16)}};
    const key=await this.key(true);
    if(!key)throw new Error('Cannot create an encrypted session key');
    const cipher=crypto.createCipher('AES256|GCM');
    try{
      await cipher.init(crypto.CryptoMode.ENCRYPT_MODE,key,params);const encrypted=await cipher.doFinal({data:plain}),base64=new util.Base64Helper();
      const stored:EncryptedSession={schema:2,iv:base64.encodeToStringSync(iv),ciphertext:base64.encodeToStringSync(encrypted.data)};
      atomicWrite(path,JSON.stringify(stored));
      try{await asset.remove(this.query(this.alias('v1')));}catch(error){if((error as BusinessError).code!==24000002)console.warn('Legacy session cleanup deferred');}
    }finally{plain.fill(0);key.clearMem();}
  }
  async clear():Promise<void> {
    const path=this.path();
    let failed=false;
    for(const alias of [this.alias('key.v2'),this.alias('v1')]){
      try{await asset.remove(this.query(alias));}
      catch(error){if((error as BusinessError).code!==24000002)failed=true;}
    }
    // Removing the purpose-specific key also invalidates a ciphertext file that
    // could not be deleted; every removal is still attempted before reporting an error.
    for(const file of [path,path+'.tmp']){
      try{if(fs.accessSync(file))fs.unlinkSync(file);}catch(error){failed=true;}
    }
    if(failed)throw new Error('Encrypted session could not be fully cleared');
  }
}
