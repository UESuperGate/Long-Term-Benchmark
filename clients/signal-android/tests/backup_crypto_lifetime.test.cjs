const assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path'),test=require('node:test');
const ts=require(path.join(process.env.DEVECO_STUDIO||'C:/Program Files/Huawei/DevEco Studio','tools/hvigor/hvigor/node_modules/typescript'));
const source=fs.readFileSync(path.join(__dirname,'../harmony/entry/src/main/ets/platform/MessageBackupCrypto.ets'),'utf8');
function load(modern,native){
 const exports={};
 new Function('exports','require',ts.transpileModule(source,{compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2020}}).outputText)(exports,name=>{
  if(name==='libsignalprobe.so')return {default:native};
  if(name==='./BackupProfile')return {BACKUP_FORWARD_SECRECY_SUPPORTED:modern};
  throw new Error(name);
 });return exports;
}
const material=()=>({backupId:Buffer.alloc(16,4),aesKey:Buffer.alloc(32,5),hmacKey:Buffer.alloc(32,6)});

test('derived secrets live through asynchronous use and clear after a failed transaction',async()=>{
 const keys=material(),key=Buffer.alloc(32,7),aci=Buffer.alloc(16,8),token=Buffer.alloc(32,9);
 let entered,release;const ready=new Promise(r=>entered=r),pending=new Promise(r=>release=r);
 const api=load(true,{deriveMessageBackupKeys(...args){assert.deepEqual(args,[key,aci,token]);return keys;}});
 const work=api.withMessageBackupKeys(key,aci,token,async value=>{
  assert.equal(value,keys);entered();await pending;assert.equal(value.aesKey[0],5);throw new Error('import failed');
 });await ready;assert.ok(keys.hmacKey.every(value=>value===6));release();
 await assert.rejects(work,/import failed/);
 for(const bytes of Object.values(keys))assert.ok(bytes.every(value=>value===0));
 assert.ok(key.every(value=>value===7));assert.ok(token.every(value=>value===9));
});

test('legacy and modern explicit-null modes retain their exact native arities; unsupported secrecy never downgrades',async()=>{
 const key=Buffer.alloc(32),aci=Buffer.alloc(16),token=Buffer.alloc(32,1);
 for(const modern of [false,true]){
  const calls=[];const api=load(modern,{deriveMessageBackupKeys(...args){calls.push(args);return material();},
   async validateMessageBackup(...args){calls.push(args);return true;}});
  assert.equal(await api.withMessageBackupKeys(key,aci,null,async keys=>keys.backupId.length),16);
  assert.deepEqual(calls[0],modern?[key,aci,null]:[key,aci]);
  assert.equal(await api.validateSignalMessageBackup(12,key,aci,null,1),true);
  assert.deepEqual(calls[1],modern?[12,key,aci,1,null]:[12,key,aci,1]);
  if(!modern){
   await assert.rejects(api.withMessageBackupKeys(key,aci,token,async()=>assert.fail()),/does not support/);
   assert.throws(()=>api.validateSignalMessageBackup(12,key,aci,token,1),/does not support/);
   assert.equal(calls.length,2);
  }
 }
});

test('invalid derivation lengths reject before use and clear every returned buffer',async()=>{
 const keys=material();keys.aesKey=Buffer.alloc(31,5);
 const api=load(true,{deriveMessageBackupKeys(){return keys;}});
 await assert.rejects(api.withMessageBackupKeys(Buffer.alloc(32),Buffer.alloc(16),null,async()=>assert.fail()),/Invalid native/);
 for(const bytes of Object.values(keys))assert.ok(bytes.every(value=>value===0));
 await assert.rejects(api.withMessageBackupKeys(Buffer.alloc(31),Buffer.alloc(16),null,async()=>assert.fail()),/Invalid Signal/);
});
