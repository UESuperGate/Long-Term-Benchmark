const fs=require('node:fs'),path=require('node:path'),assert=require('node:assert/strict'),test=require('node:test'),crypto=require('node:crypto');
const ts=require('C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');
function harness(){
 const borrowed=[],keys=[];
 const platform={CryptoMode:{ENCRYPT_MODE:1,DECRYPT_MODE:2},
  createRandom:()=>({async generateRandom(n){const data=Uint8Array.from(crypto.randomBytes(n));borrowed.push(data);return {data};}}),
  createSymKeyGenerator:()=>({async convertKey({data}){const key={data:Buffer.from(data),cleared:false,clearMem(){this.data.fill(0);this.cleared=true;}};keys.push(key);return key;}}),
  createCipher:()=>{let operation;return {
   async init(mode,key,params){
    operation=mode===1?crypto.createCipheriv('aes-256-gcm',key.data,params.iv.data):crypto.createDecipheriv('aes-256-gcm',key.data,params.iv.data);
    operation.setAAD(params.aad.data);if(mode===2)operation.setAuthTag(params.authTag.data);this.mode=mode;
   },
   async doFinal({data}){borrowed.push(data);const content=Buffer.concat([operation.update(data),operation.final()]);const result=this.mode===1?Buffer.concat([content,operation.getAuthTag()]):content;return this.mode===2&&result.length===0?null:{data:Uint8Array.from(result)};}
  };}
 };
 const source=fs.readFileSync(path.join(__dirname,'../harmony/entry/src/main/ets/platform/SignalProfileAvatar.ets'),'utf8');
 const output=ts.transpileModule(source,{compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2020}}).outputText;
 const exports={};new Function('exports','require',output)(exports,()=>({default:platform}));return {...exports,borrowed,keys};
}
const publicKey=Buffer.from(Array.from({length:32},(_,i)=>i));
test('production avatar bytes interoperate with independent GCM framing without profile padding',async()=>{
 for(const length of [0,1,16,17,582,1025,65537]){
  const h=harness(),plain=Buffer.from(Array.from({length},(_,i)=>(i*29+255)%256));
  const encrypted=await h.encryptSignalProfileAvatar(publicKey,plain);assert.equal(encrypted.length,length+28);
  const decrypt=crypto.createDecipheriv('aes-256-gcm',publicKey,encrypted.subarray(0,12));decrypt.setAuthTag(encrypted.subarray(-16));
  assert.deepEqual(Buffer.concat([decrypt.update(encrypted.subarray(12,-16)),decrypt.final()]),plain);
  assert.deepEqual(Buffer.from(await h.decryptSignalProfileAvatar(publicKey,encrypted)),plain);
  assert(h.keys.every(k=>k.cleared&&k.data.every(b=>b===0)));assert(h.borrowed.every(b=>b.every(v=>v===0)));
 }
});
test('nonce, binary content, tag, truncated frame and wrong key never return plaintext',async()=>{
 const h=harness(),encrypted=await h.encryptSignalProfileAvatar(publicKey,Buffer.from([0,255,0,1]));
 for(const offset of [0,12,encrypted.length-1]){const bad=encrypted.slice();bad[offset]^=1;await assert.rejects(()=>h.decryptSignalProfileAvatar(publicKey,bad));}
 await assert.rejects(()=>h.decryptSignalProfileAvatar(Buffer.alloc(32,99),encrypted));
 await assert.rejects(()=>h.decryptSignalProfileAvatar(publicKey,encrypted.subarray(0,27)));
 assert(h.keys.every(k=>k.cleared));assert(h.borrowed.every(b=>b.every(v=>v===0)));
});
test('asynchronous encryption owns its input and preserves caller key and byte arrays',async()=>{
 const h=harness(),plain=Uint8Array.from([0,255,42]),key=Uint8Array.from(publicKey),before=key.slice();
 const pending=h.encryptSignalProfileAvatar(key,plain);plain.fill(7);const encrypted=await pending;
 assert.deepEqual(Buffer.from(await h.decryptSignalProfileAvatar(key,encrypted)),Buffer.from([0,255,42]));
 assert.deepEqual(key,before);assert.deepEqual(plain,Uint8Array.from([7,7,7]));
});
