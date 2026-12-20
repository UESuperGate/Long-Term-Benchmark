const assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path'),test=require('node:test');
const ts=require(path.join(process.env.DEVECO_STUDIO||'C:/Program Files/Huawei/DevEco Studio','tools/hvigor/hvigor/node_modules/typescript'));
const file=path.join(__dirname,'../harmony/entry/src/main/ets/core/BackupFrameStream.ts');
const exportsObject={};
new Function('exports',ts.transpileModule(fs.readFileSync(file,'utf8'),{compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2020}}).outputText)(exportsObject);
const {BackupFrameStream,backupFrameLengthPrefix,MAX_BACKUP_FRAME_BYTES}=exportsObject;

test('canonical upstream header and frame bytes survive one-byte and arbitrary chunk boundaries',async()=>{
 for(const sdk of ['0691','01022','01030']){
 const source=fs.readFileSync(path.join(__dirname,'../../../_sources/libsignal-v'+sdk+'/rust/message-backup/tests/res/canonical-backup.binproto'));
 for(const size of [1,2,7,128,1024]){
  const decoded=[];
  const parser=new BackupFrameStream(async(header,bytes)=>decoded.push({header,bytes:Buffer.from(bytes)}));
  for(let i=0;i<source.length;i+=size)await parser.push(source.subarray(i,i+size));
  assert.equal(parser.finish(),decoded.length);assert.ok(decoded.length>1);
  assert.equal(decoded[0].header,true);assert.ok(decoded.slice(1).every(frame=>!frame.header));
  const roundtrip=Buffer.concat(decoded.flatMap(frame=>[backupFrameLengthPrefix(frame.bytes.length),frame.bytes]));
  assert.deepEqual(roundtrip,source);
 }
 }
});

test('consumer lifetime is bounded, serialized and supports an empty protobuf frame',async()=>{
 const retained=[],copied=[];
 const parser=new BackupFrameStream(async(header,bytes)=>{retained.push(bytes);copied.push(Buffer.from(bytes));});
 await parser.push(Uint8Array.from([0,2,8,1,1,3]));
 assert.deepEqual(copied,[Buffer.alloc(0),Buffer.from([8,1]),Buffer.from([3])]);
 assert.ok(retained.every(bytes=>bytes.every(value=>value===0)));assert.equal(parser.finish(),3);
 assert.equal(parser.finish(),3);await assert.rejects(parser.push(Uint8Array.of(0)),/closed/);
});

test('malformed prefixes reject before large allocation and prefix generation enforces the Android limit',async()=>{
 for(const value of [-1,NaN,1.5,MAX_BACKUP_FRAME_BYTES+1])assert.throws(()=>backupFrameLengthPrefix(value),/limit/);
 for(const value of [0,127,128,16384,MAX_BACKUP_FRAME_BYTES]){
  const prefix=backupFrameLengthPrefix(value);let actual=0,factor=1;
  for(const byte of prefix){actual+=(byte%128)*factor;factor*=128;}assert.equal(actual,value);
 }
 const parser=new BackupFrameStream(async()=>assert.fail('No frame from an oversized prefix'));
 await assert.rejects(parser.push(Uint8Array.of(255,255,255,127)),/limit/);
 assert.throws(()=>parser.finish(),/failed/);
});

test('truncated length or frame fails at end and clears partial plaintext',async()=>{
 for(const data of [[128],[3,1,2]]){
  const parser=new BackupFrameStream(async()=>assert.fail());await parser.push(Uint8Array.from(data));
  assert.throws(()=>parser.finish(),/Truncated/);await assert.rejects(parser.push(Uint8Array.of(1)),/closed/);
 }
});

test('backpressure rejects concurrent pushes, and a failed consumer clears data without continuing import',async()=>{
 let release,entered;const ready=new Promise(resolve=>entered=resolve),wait=new Promise(resolve=>release=resolve);
 let retained;const parser=new BackupFrameStream(async(header,bytes)=>{retained=bytes;entered();await wait;throw new Error('database write failed');});
 const first=parser.push(Uint8Array.of(2,8,1));await ready;
 await assert.rejects(parser.push(Uint8Array.of(0)),/previous/);assert.throws(()=>parser.finish(),/previous/);
 release();await assert.rejects(first,/database write failed/);assert.deepEqual(Array.from(retained),[0,0]);
 await assert.rejects(parser.push(Uint8Array.of(0)),/closed/);assert.throws(()=>parser.finish(),/failed/);
});
