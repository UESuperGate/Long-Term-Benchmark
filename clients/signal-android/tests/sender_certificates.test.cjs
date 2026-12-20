// Host orchestration tests only. The metadata double below is deliberately not
// a certificate parser; real SDK parsing and cold OS storage need device proof.
const fs=require('node:fs'),path=require('node:path'),test=require('node:test'),assert=require('node:assert/strict');
const ts=require('C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');
function load(file,modules){const exported={};const code=ts.transpileModule(fs.readFileSync(path.join(__dirname,'../harmony/entry/src/main/ets',file),'utf8'),{compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2020}}).outputText;new Function('exports','require',code)(exported,n=>{assert(n in modules,n);return modules[n];});return exported;}
function harness(sdkVersion='8.30.0'){
 const records=new Map(),writes=[],inputs=[],parsed=[];
 class Storage{constructor(directory,account,purpose){this.key=directory+account+purpose;}async read(){return records.has(this.key)?new Uint8Array(records.get(this.key)):null;}async write(bytes,replace){assert.equal(replace,records.has(this.key));records.set(this.key,new Uint8Array(bytes));writes.push(JSON.parse(new TextDecoder().decode(bytes)));}}
 class HttpError extends Error{constructor(status){super('http');this.status=status;}}
 const util={TextDecoder:class{decodeToString(b){return new TextDecoder().decode(b);}},TextEncoder:class{encodeInto(s){return new TextEncoder().encode(s);}},Base64Helper:class{decodeSync(s){return new Uint8Array(Buffer.from(s,'base64'));}encodeToStringSync(b){return Buffer.from(b).toString('base64');}}};
 const policy=load('core/SenderCertificatePolicy.ts',{});
 const native={senderCertificateExpiration(bytes){parsed.push(bytes);if(bytes[0]===0)throw Error('invalid test metadata');return Date.now()+bytes[0]*86400000;}};
 const {SenderCertificates}=load('platform/SenderCertificates.ets',{'@ohos.util':{default:util},'libsignalprobe.so':{default:native},'./EncryptedPreKey':{EncryptedPreKey:Storage},'./RegistrationTransport':{SenderCertificateHttpError:HttpError},'../core/SenderCertificatePolicy':policy,'./ProtocolProfile':{SIGNAL_ANDROID_VERSION:sdkVersion}});
 const account={uuid:'659aa5f4-a28d-fcc1-1ea1-b997537a3d95'},create=(origin='http://127.0.0.1:18784',version='8.30.0')=>new SenderCertificates('/fixture',origin,account,version);
 const transport={async fetchSenderCertificate(a,password,full){assert.equal(a,account);const bytes=Uint8Array.of(full?3:2);inputs.push(bytes);return bytes;}};
 return {records,writes,inputs,parsed,HttpError,policy,account,create,transport};
}
test('both modern versions keep privacy required-types distinct from rotation fetch order',()=>{
 const {policy:p}=harness();for(const mode of [0,1,2]){assert.deepEqual(p.requiredSenderCertificateTypes(true,mode),['aci-only']);assert.deepEqual(p.requiredSenderCertificateTypes(false,mode),[mode===1?'aci-and-e164':'aci-only']);}
 assert.deepEqual(p.allSenderCertificateTypes(false),['aci-and-e164','aci-only']);assert.deepEqual(p.allSenderCertificateTypes(true),['aci-only']);
});
test('the 8.30 manager cannot silently substitute time-based predicates for the 8.28 process latch',()=>{
 const h=harness();for(const version of ['8.28.4','7.40.2',''])assert.throws(()=>h.create('http://127.0.0.1:18784',version),/exact 8.30/);
 assert.throws(()=>harness('8.28.4').create(),/packaged SDK/);
});
test('empty/corrupt metadata gates sends; partial persistence, ownership, and cold-instance reads',async()=>{
 const h=harness(),manager=h.create();assert.equal((await manager.status(false,0,0)).isMet,false);
 assert.equal((await manager.rotate(h.transport,'fixture',false,0,0)).isMet,true);
 assert.equal(h.writes.length,3);assert.equal(h.writes[0].lastRotationTime,0);assert(h.writes[2].lastRotationTime>0);
 assert(h.inputs.every(b=>b.every(v=>v===0)));assert(h.parsed.every(b=>b.every(v=>v===0)));
 assert.equal((await h.create().status(false,0,0)).isMet,true);
 const key=[...h.records.keys()][0],record=h.writes.at(-1);record.certificates['aci-only']=Buffer.from([0]).toString('base64');h.records.set(key,new TextEncoder().encode(JSON.stringify(record)));
 assert.equal((await h.create().status(false,0,0)).isMet,false);await assert.rejects(()=>h.create('http://127.0.0.1:18785').status(false,0,0),/record/);
});
test('optional HTTP rejection is skipped, required HTTP rejection and optional transport failure propagate',async()=>{
 const h=harness();let calls=[];
 const transport={async fetchSenderCertificate(a,p,full){calls.push(full);if(full)throw new h.HttpError(503);return Uint8Array.of(2);}};
 assert.equal((await h.create().rotate(transport,'fixture',false,0,0)).isMet,true);assert.deepEqual(calls,[true,false]);
 const h2=harness();await assert.rejects(()=>h2.create().rotate({async fetchSenderCertificate(){throw new h2.HttpError(503);}},'fixture',false,1,0));assert.equal(h2.writes.length,0);
 const h3=harness();await assert.rejects(()=>h3.create().rotate({async fetchSenderCertificate(){throw Error('transport disconnected');}},'fixture',false,0,0),/disconnected/);assert.equal(h3.writes.length,0);
});
test('a required second-type failure preserves the first certificate without marking successful rotation',async()=>{
 const h=harness(),transport={async fetchSenderCertificate(a,p,full){if(!full)throw new h.HttpError(500);return Uint8Array.of(3);}};
 await assert.rejects(()=>h.create().rotate(transport,'fixture',false,0,0));assert.equal(h.writes.length,1);assert.equal(h.writes[0].lastRotationTime,0);assert(h.writes[0].certificates['aci-and-e164']);assert.equal((await h.create().status(false,0,0)).isMet,false);
});
test('malformed persisted container and unknown types fail closed before another rotation can overwrite them',async()=>{
 const h=harness();await h.create().rotate(h.transport,'fixture',true,0,0);
 const key=[...h.records.keys()][0],good=h.writes.at(-1);
 for(const certificates of [[],{'unexpected':'AA=='},{'aci-only':23},{'aci-only':'a'.repeat(5465)}]){
  h.records.set(key,new TextEncoder().encode(JSON.stringify({...good,certificates})));
  await assert.rejects(()=>h.create().status(true,0,0),/certificate/);
  const before=h.writes.length;await assert.rejects(()=>h.create().rotate(h.transport,'fixture',true,0,0),/certificate/);assert.equal(h.writes.length,before);
 }
});
test('same-owner concurrent rotations serialize and an error releases the next owner',async()=>{
 const h=harness();let active=0,maximum=0,call=0;
 const transport={async fetchSenderCertificate(){active++;maximum=Math.max(maximum,active);await new Promise(r=>setTimeout(r,3));active--;if(call++===0)throw new h.HttpError(500);return Uint8Array.of(2);}};
 const results=await Promise.allSettled([h.create().rotate(transport,'fixture',true,0,0),h.create().rotate(transport,'fixture',true,0,0)]);
 assert.equal(maximum,1);assert.equal(results[0].status,'rejected');assert.equal(results[1].status,'fulfilled');assert.equal(results[1].value.isMet,true);
});
