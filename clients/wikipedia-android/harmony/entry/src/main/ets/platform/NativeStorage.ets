import fs from '@ohos.file.fs';
import crypto from '@ohos.security.cryptoFramework';
import util from '@ohos.util';
import asset from '@ohos.security.asset';
import { BusinessError } from '@ohos.base';
import { StateStorage, DocumentStorage } from '../core/WikiModel';
import { ResourceRecord, ResourceStorage } from '../core/Offline';

function atomicWrite(path: string, value: string): void {
  const file = fs.openSync(path + '.tmp', fs.OpenMode.READ_WRITE | fs.OpenMode.CREATE | fs.OpenMode.TRUNC);
  try {
    const bytes=new util.TextEncoder().encodeInto(value);let offset=0;
    while(offset<bytes.length){const count=fs.writeSync(file.fd,bytes.slice(offset).buffer);if(count<=0)throw new Error('Storage write was incomplete');offset+=count;}
    fs.fsyncSync(file.fd);
  } finally { fs.closeSync(file); }
  fs.renameSync(path + '.tmp', path);
}

export class NativeStateStorage implements StateStorage {
  private directory: string;
  private name: string;
  constructor(directory: string, name: string = 'library.json') { this.directory = directory; this.name = name; }
  async read(): Promise<string> { const path = this.directory + '/' + this.name; return fs.accessSync(path) ? fs.readTextSync(path) : ''; }
  async write(value: string): Promise<void> { atomicWrite(this.directory + '/' + this.name, value); }
}

export class NativeResourceStorage implements ResourceStorage {
  private directory: string;
  constructor(directory: string) { this.directory = directory + '/offline-resources'; if (!fs.accessSync(this.directory)) fs.mkdirSync(this.directory); }
  private path(key: string): string { if (!/^[a-f0-9]{64}$/.test(key)) throw new Error('Invalid resource key'); return this.directory + '/' + key; }
  imageSource(record: ResourceRecord): string { return 'file://' + this.path(record.key); }
  localPath(record:ResourceRecord):string {return this.path(record.key);}
  private async hash(bytes: ArrayBuffer): Promise<string> {
    const md = crypto.createMd('SHA256'); await md.update({ data: new Uint8Array(bytes) });
    const result = await md.digest(); let key = ''; result.data.forEach((b: number) => { key += b.toString(16).padStart(2, '0'); }); return key;
  }
  async put(url: string, bytes: ArrayBuffer, mime: string): Promise<ResourceRecord> {
    const key = await this.hash(bytes); const path = this.path(key);
    const file = fs.openSync(path + '.tmp', fs.OpenMode.READ_WRITE | fs.OpenMode.CREATE | fs.OpenMode.TRUNC);
    try {
      let offset = 0;
      while (offset < bytes.byteLength) { const count = fs.writeSync(file.fd, bytes.slice(offset)); if (count <= 0) throw new Error('Resource write failed'); offset += count; }
      fs.fsyncSync(file.fd);
    } finally { fs.closeSync(file); }
    fs.renameSync(path + '.tmp', path);
    return { url, key, bytes: bytes.byteLength, mime };
  }
  read(record: ResourceRecord): ArrayBuffer | null {
    const path = this.path(record.key); if (!fs.accessSync(path) || fs.statSync(path).size !== record.bytes) return null;
    const file = fs.openSync(path, fs.OpenMode.READ_ONLY); const data = new ArrayBuffer(record.bytes);
    try { let offset = 0; while (offset < record.bytes) { const remaining = new ArrayBuffer(record.bytes - offset); const size = fs.readSync(file.fd, remaining, { offset }); if (size <= 0) return null; new Uint8Array(data).set(new Uint8Array(remaining, 0, size), offset); offset += size; } } finally { fs.closeSync(file); }
    return data;
  }
  async verify(record: ResourceRecord): Promise<boolean> { const data = this.read(record); return data !== null && await this.hash(data) === record.key; }
  async collect(keys: string[]): Promise<void> {
    fs.listFileSync(this.directory).forEach((key: string) => { if (/^[a-f0-9]{64}(\.tmp)?$/.test(key) && !keys.includes(key)) fs.unlinkSync(this.directory + '/' + key); });
  }
}

export class NativeDocumentStorage implements DocumentStorage {
  private directory: string;
  constructor(directory: string) { this.directory = directory; }
  private async path(key: string): Promise<string> {
    const md = crypto.createMd('SHA256'); await md.update({ data: new util.TextEncoder().encodeInto(key) });
    const result = await md.digest(); let name = '';
    result.data.forEach((byte: number) => { name += byte.toString(16).padStart(2, '0'); });
    return this.directory + '/article-' + name + '.json';
  }
  async read(key: string): Promise<string> { const path = await this.path(key); return fs.accessSync(path) ? fs.readTextSync(path) : ''; }
  async write(key: string, value: string): Promise<void> { atomicWrite(await this.path(key), value); }
  async remove(key: string): Promise<void> { const path = await this.path(key); if (fs.accessSync(path)) fs.unlinkSync(path); }
}

interface EncryptedSession {schema:number;iv:string;ciphertext:string;}
export class SecureSessionStorage {
  private directory:string='';
  configure(directory:string):void {if(!directory)throw new Error('Session storage directory is missing');this.directory=directory;}
  private path():string {if(!this.directory)throw new Error('Session storage has not been initialized');return this.directory+'/session-v2.enc';}
  private query(alias:string):asset.AssetMap {const result:asset.AssetMap=new Map();result.set(asset.Tag.ALIAS,new util.TextEncoder().encodeInto(alias));return result;}
  private async secret(alias:string):Promise<Uint8Array|null> {
    const query=this.query(alias);query.set(asset.Tag.RETURN_TYPE,asset.ReturnType.ALL);
    try{const rows=await asset.query(query);return rows.length?rows[0].get(asset.Tag.SECRET) as Uint8Array:null;}
    catch(error){if((error as BusinessError).code===24000002)return null;throw error as Error;}
  }
  private async key(create:boolean):Promise<crypto.SymKey> {
    let bytes=await this.secret('wikipedia.cookies.key.v2');
    if(!bytes){
      if(!create)throw new Error('Encrypted session key is unavailable');
      bytes=(await crypto.createRandom().generateRandom(32)).data;
      const attrs=this.query('wikipedia.cookies.key.v2');attrs.set(asset.Tag.SECRET,bytes);attrs.set(asset.Tag.ACCESSIBILITY,asset.Accessibility.DEVICE_FIRST_UNLOCKED);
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
      const params:crypto.GcmParamsSpec={algName:'GcmParamsSpec',iv:{data:iv},aad:{data:new util.TextEncoder().encodeInto('wikipedia.cookies.v2')},authTag:{data:encrypted.slice(-16)}};
      const cipher=crypto.createCipher('AES256|GCM');const key=await this.key(false);
      try{
        await cipher.init(crypto.CryptoMode.DECRYPT_MODE,key,params);
        const plain=await cipher.doFinal({data:encrypted.slice(0,-16)});
        try{return new util.TextDecoder('utf-8',{fatal:true}).decodeToString(plain.data);}finally{plain.data.fill(0);}
      }finally{key.clearMem();}
    }
    const previous=await this.secret('wikipedia.cookies.v1');if(!previous)return '';
    try{const text=new util.TextDecoder().decodeToString(previous);await this.write(text);return text;}finally{previous.fill(0);}
  }
  async write(value:string):Promise<void> {
    const path=this.path(),iv=(await crypto.createRandom().generateRandom(12)).data,plain=new util.TextEncoder().encodeInto(value);
    const params:crypto.GcmParamsSpec={algName:'GcmParamsSpec',iv:{data:iv},aad:{data:new util.TextEncoder().encodeInto('wikipedia.cookies.v2')},authTag:{data:new Uint8Array(16)}};
    const key=await this.key(!fs.accessSync(path)),cipher=crypto.createCipher('AES256|GCM');
    try{
      await cipher.init(crypto.CryptoMode.ENCRYPT_MODE,key,params);const encrypted=await cipher.doFinal({data:plain}),base64=new util.Base64Helper();
      const stored:EncryptedSession={schema:2,iv:base64.encodeToStringSync(iv),ciphertext:base64.encodeToStringSync(encrypted.data)};
      atomicWrite(path,JSON.stringify(stored));
      try{await asset.remove(this.query('wikipedia.cookies.v1'));}catch(error){if((error as BusinessError).code!==24000002)console.warn('Legacy session cleanup deferred');}
    }finally{plain.fill(0);key.clearMem();}
  }
}
