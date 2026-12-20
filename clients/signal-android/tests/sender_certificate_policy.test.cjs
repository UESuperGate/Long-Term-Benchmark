const fs=require('node:fs'),path=require('node:path'),test=require('node:test'),assert=require('node:assert/strict');
const ts=require('C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');
const source=fs.readFileSync(path.join(__dirname,'../harmony/entry/src/main/ets/core/SenderCertificatePolicy.ts'),'utf8');
const code=ts.transpileModule(source,{compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2020}}).outputText;
const exported={};new Function('exports',code)(exported);const policy=exported.senderCertificateConstraint,day=86400000;
test('required privacy types use earliest expiration and only the server offset after successful parsing',()=>{
 assert.deepEqual(policy(['aci-only','aci-and-e164'],{'aci-only':4*day,'aci-and-e164':3*day},day,17),{expiresAt:3*day+17,isMet:true,shouldRotate:false});
 assert.deepEqual(policy(['aci-only'],{'aci-and-e164':9*day},day,1000),{expiresAt:0,isMet:false,shouldRotate:true});
 assert.deepEqual(policy(['aci-only'],{'aci-only':null},day,1000),{expiresAt:0,isMet:false,shouldRotate:true});
});
test('exact original boundary: expiration is strict but one-day rotation lead uses greater-than',()=>{
 assert.deepEqual(policy(['aci-only'],{'aci-only':3*day},2*day,0),{expiresAt:3*day,isMet:true,shouldRotate:false});
 assert.equal(policy(['aci-only'],{'aci-only':3*day},2*day+1,0).shouldRotate,true);
 assert.equal(policy(['aci-only'],{'aci-only':3*day},3*day-1,0).isMet,true);
 assert.equal(policy(['aci-only'],{'aci-only':3*day},3*day,0).isMet,false);
});
test('empty required types and negative server offset retain the source semantics',()=>{
 assert.deepEqual(policy([],{},5*day,0),{expiresAt:null,isMet:true,shouldRotate:false});
 assert.equal(policy(['aci-only'],{'aci-only':3*day},3*day-1,-1).isMet,false);
});
test('malformed native metadata never permits a send, invalid clock/type cannot silently coerce',()=>{
 for(const expiry of [NaN,Infinity,1.5,-1,undefined])assert.equal(policy(['aci-only'],{'aci-only':expiry},day,0).isMet,false);
 assert.throws(()=>policy(['unknown'],{},day,0));assert.throws(()=>policy([],{},NaN,0));
 assert.throws(()=>policy(['aci-only'],{'aci-only':Number.MAX_SAFE_INTEGER},day,1));
});
test('8.28 fresh-process near-expiry gating differs from 8.30 and ignores server offsets',()=>{
 const check=exported.checkSenderCertificateValidity828;
 assert.deepEqual(check(false,['aci-only'],{'aci-only':3*day},2*day),{isMet:true,shouldRotate:false});
 assert.deepEqual(check(false,['aci-only'],{'aci-only':3*day},2*day+1),{isMet:false,shouldRotate:true});
 assert.equal(policy(['aci-only'],{'aci-only':3*day},2*day+1,0).isMet,true);
});
test('8.28 does not clear a previously true latch for missing, malformed or expired bytes',()=>{
 const check=exported.checkSenderCertificateValidity828;
 for(const value of [null,undefined,NaN,1]){
  assert.deepEqual(check(true,['aci-only'],{'aci-only':value},4*day),{isMet:true,shouldRotate:true});
  assert.equal(check(false,['aci-only'],{'aci-only':value},4*day).isMet,false);
 }
 assert.deepEqual(check(false,[],{},day),{isMet:true,shouldRotate:false});
});
