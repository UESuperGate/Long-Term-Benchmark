import asset from '@ohos.security.asset';
import crypto from '@ohos.security.cryptoFramework';
import util from '@ohos.util';
import { BusinessError } from '@ohos.base';

export type ProtectedPinResult = 'correct' | 'wrong' | 'locked_out';

// Authoritative app-wide PIN configuration. No PIN is stored in preferences or
// in the prototype core controller. Both verifier and attempt counter use Asset.
export class ProtectedPin {
  private static busy: boolean = false;
  private readonly alias: Uint8Array = new util.TextEncoder().encodeInto('elementx.application.pin.v1');
  readonly maxAttempts: number = 3;

  private async read():Promise<Uint8Array|undefined> {
    const query:asset.AssetMap=new Map();query.set(asset.Tag.ALIAS,this.alias);query.set(asset.Tag.RETURN_TYPE,asset.ReturnType.ALL);
    let rows:asset.AssetMap[];
    try { rows=await asset.query(query); }
    catch(error) { if((error as BusinessError).code===24000002)return undefined;throw error as Error; }
    if(rows.length===0)return undefined;
    if(rows.length!==1)throw new Error('Ambiguous protected PIN configuration');
    const bytes=rows[0].get(asset.Tag.SECRET) as Uint8Array;
    if(!bytes||bytes.length!==54||bytes[0]!==76||bytes[1]!==84||bytes[2]!==80||bytes[3]!==49||bytes[4]!==4||bytes[5]>this.maxAttempts){
      if(bytes)bytes.fill(0);throw new Error('Invalid protected PIN configuration');
    }
    return bytes;
  }

  async hasConfigured():Promise<boolean> { const bytes=await this.read();if(!bytes)return false;bytes.fill(0);return true; }

  async attemptsRemaining():Promise<number> { const bytes=await this.read();if(!bytes)throw new Error('Application PIN is not configured');try{return this.maxAttempts-bytes[5];}finally{bytes.fill(0);} }

  private async derive(pin:string,salt:Uint8Array):Promise<Uint8Array> {
    const password=new util.TextEncoder().encodeInto(pin);
    const params:crypto.PBKDF2Spec={algName:'PBKDF2',password:password,salt:salt,iterations:100000,keySize:32};
    try {
      const derived=(await crypto.createKdf('PBKDF2|SHA256').generateSecret(params)).data;
      if(derived.length!==32){derived.fill(0);throw new Error('Unexpected protected PIN verifier size');}
      return derived;
    }
    finally { password.fill(0); }
  }

  async configure(pin:string):Promise<void> {
    if(!/^\d{4}$/.test(pin)||pin==='0000'||pin==='1234')throw new Error('Choose a permitted four digit application PIN');
    if(ProtectedPin.busy)throw new Error('PIN storage operation is already running');ProtectedPin.busy=true;
    try {
      if(await this.hasConfigured())throw new Error('Existing application PIN must be verified before changing it');
      const salt=(await crypto.createRandom().generateRandom(16)).data;
      const digest=await this.derive(pin,salt);const record=new Uint8Array(54);record.set([76,84,80,49,4,0]);record.set(salt,6);record.set(digest,22);
      const attrs:asset.AssetMap=new Map();attrs.set(asset.Tag.ALIAS,this.alias);attrs.set(asset.Tag.SECRET,record);attrs.set(asset.Tag.ACCESSIBILITY,asset.Accessibility.DEVICE_FIRST_UNLOCKED);
      try { await asset.add(attrs); } finally { salt.fill(0);digest.fill(0);record.fill(0); }
    } finally { ProtectedPin.busy=false; }
  }

  async clearAfterLogout():Promise<void> {
    const query:asset.AssetMap=new Map();query.set(asset.Tag.ALIAS,this.alias);
    try { await asset.remove(query); } catch(error) { if((error as BusinessError).code!==24000002)throw error as Error; }
  }

  async verify(pin:string):Promise<ProtectedPinResult> {
    if(ProtectedPin.busy)throw new Error('PIN verification is already running');ProtectedPin.busy=true;
    let record:Uint8Array|undefined;
    try {
      record=await this.read();if(!record)throw new Error('Application PIN is not configured');
      if(record[5]>=this.maxAttempts)return 'locked_out';
      let matches=false;
      if(/^\d{4}$/.test(pin)){
        const salt=record.slice(6,22),digest=await this.derive(pin,salt);let difference=0;
        try { for(let index=0;index<32;index++)difference|=digest[index]^record[22+index];matches=difference===0; }
        finally { salt.fill(0);digest.fill(0); }
      }
      record[5]=matches?0:record[5]+1;
      const query:asset.AssetMap=new Map();query.set(asset.Tag.ALIAS,this.alias);const update:asset.AssetMap=new Map();update.set(asset.Tag.SECRET,record);await asset.update(query,update);
      return matches?'correct':record[5]>=this.maxAttempts?'locked_out':'wrong';
    } finally { if(record)record.fill(0);ProtectedPin.busy=false; }
  }
}
