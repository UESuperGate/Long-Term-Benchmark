const fs=require('node:fs'),path=require('node:path'),assert=require('node:assert/strict'),test=require('node:test');
const ts=require('C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');
function harness(uploadStatus=204){
 const calls=[],connections=[],uploaded=[];
 const form={key:'profiles/public-account/public-object',credential:'local-fixture',acl:'private',algorithm:'AWS4-HMAC-SHA256',date:'20261217T000000Z',policy:'public-policy',signature:'public-signature'};
 const http={RequestMethod:{POST:'POST',PUT:'PUT'},HttpDataType:{STRING:1},createHttp(){const connection={destroyed:false,destroy(){this.destroyed=true;},async request(url,options){calls.push({url,options});if(options.multiFormDataList)uploaded.push(new Uint8Array(options.multiFormDataList[8].data).slice());return calls.length===1?{responseCode:200,result:JSON.stringify(form)}:{responseCode:uploadStatus,result:''};}};connections.push(connection);return connection;}};
 const modules={'@ohos.net.http':{default:http},'@ohos.util':{default:{TextEncoder:class{encodeInto(s){return new TextEncoder().encode(s);}},Base64Helper:class{encodeToStringSync(b){return Buffer.from(b).toString('base64');}}}},'./LocalIdentity':{LocalIdentity:class{}},'./ProtocolProfile':{REGISTRATION_PRE_KEY_ID_LIMIT:0x7fffffff},'./SignalProfileKeyStore':{},'libsignalprobe.so':{default:{}},'./SignalAttachment':{}};
 const output=ts.transpileModule(fs.readFileSync(path.join(__dirname,'../harmony/entry/src/main/ets/platform/RegistrationTransport.ets'),'utf8'),{compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2020}}).outputText;
 const exports={};new Function('exports','require',output)(exports,name=>{assert(name in modules,name);return modules[name];});
 return {transport:new exports.RegistrationTransport('http://127.0.0.1:18783'),calls,connections,form,uploaded,http};
}
const account={uuid:'659aa5f4-a28d-fcc1-1ea1-b997537a3d95',pni:'public-fixture-pni',number:'+12025550134',storageCapable:false};
const profile={version:'a'.repeat(64),avatar:true,sameAvatar:false,name:'opaque-name',about:'opaque-about',aboutEmoji:'opaque-emoji',paymentAddress:'opaque-payment',phoneNumberSharing:'opaque-policy',commitment:'opaque-commitment',badgeIds:['fixture-badge']};
test('product profile write preserves all fields and sends original signed CDN multipart without account credentials',async()=>{
 const h=harness(),input=Uint8Array.from({length:40},(_,i)=>i),before=input.slice();
 assert.equal(await h.transport.writeOwnProfileWithAvatar(account,'public-fixture-password',profile,input,'image/jpeg'),h.form.key);
 assert.equal(h.calls.length,2);assert.deepEqual(JSON.parse(h.calls[0].options.extraData),profile);assert.match(h.calls[0].options.header.Authorization,/^Basic /);
 const upload=h.calls[1];assert.equal(upload.url,'http://127.0.0.1:18783/');assert.deepEqual(Object.keys(upload.options.header),['Content-Type']);
 assert.deepEqual(upload.options.multiFormDataList.map(p=>p.name),['acl','key','policy','Content-Type','x-amz-algorithm','x-amz-credential','x-amz-date','x-amz-signature','file']);
 const file=upload.options.multiFormDataList[8];assert.equal(file.remoteFileName,'file');assert.equal(file.contentType,'image/jpeg');
 assert.deepEqual(h.uploaded,[before]);assert(new Uint8Array(file.data).every(b=>b===0));assert.deepEqual(input,before);assert(h.connections.every(c=>c.destroyed));
});
test('failed CDN upload rejects, clears owned bytes, keeps caller bytes and does not replay a profile mutation',async()=>{
 const h=harness(503),input=new Uint8Array(40).fill(93);
 await assert.rejects(()=>h.transport.writeOwnProfileWithAvatar(account,'public-fixture-password',profile,input,'image/jpeg'),/503/);
 assert.equal(h.calls.length,2);assert(new Uint8Array(h.calls[1].options.multiFormDataList[8].data).every(b=>b===0));assert(input.every(b=>b===93));assert(h.connections.every(c=>c.destroyed));
});
test('keep-avatar, short ciphertext and header injection fail before sending a mutation',async()=>{
 const h=harness();
 for(const [write,bytes,mime] of [[{...profile,sameAvatar:true},new Uint8Array(40),'image/jpeg'],[profile,new Uint8Array(27),'image/jpeg'],[profile,new Uint8Array(40),'image/jpeg\r\nAuthorization: leak']]){
  await assert.rejects(()=>h.transport.writeOwnProfileWithAvatar(account,'public-fixture-password',write,bytes,mime));
 }
 assert.equal(h.calls.length,0);
});
test('own profile read binds authenticated owner and exact version; HTTP errors do not mutate',async()=>{
 const h=harness();h.http.RequestMethod.GET='GET';let destroyed=0;
 h.http.createHttp=()=>({destroy(){destroyed++;},async request(url,options){h.calls.push({url,options});return {responseCode:200,result:JSON.stringify({uuid:account.uuid,name:'opaque',phoneNumberSharing:null})};}});
 const value=await h.transport.fetchOwnVersionedProfile(account,'public-fixture-password',profile.version);
 assert.equal(value.name,'opaque');assert.equal(value.phoneNumberSharing,null);
 assert.equal(h.calls[0].url,'http://127.0.0.1:18783/v1/profile/'+account.uuid+'/'+profile.version);
 assert.equal(h.calls[0].options.method,'GET');assert.match(h.calls[0].options.header.Authorization,/^Basic /);
 assert.equal(h.calls[0].options.extraData,undefined);assert.equal(destroyed,1);
 for(const result of [{uuid:'different-owner'},{uuid:23},null,[],{}]){
  h.http.createHttp=()=>({destroy(){destroyed++;},async request(){return {responseCode:200,result:JSON.stringify(result)};}});
  if(result && !Array.isArray(result) && result.uuid===undefined)assert.deepEqual(await h.transport.fetchOwnVersionedProfile(account,'p',profile.version),{});
  else await assert.rejects(()=>h.transport.fetchOwnVersionedProfile(account,'p',profile.version),/owner/);
 }
 for(const status of [401,404,429,503]){
  h.http.createHttp=()=>({destroy(){destroyed++;},async request(){return {responseCode:status,result:'{}'};}});
  await assert.rejects(()=>h.transport.fetchOwnVersionedProfile(account,'p',profile.version),new RegExp(String(status)));
 }
 await assert.rejects(()=>h.transport.fetchOwnVersionedProfile(account,'p','../wrong'));
});
function stream(h,bytes,status=200){
 const observed={destroyed:false,options:null,url:null};
 h.http.RequestMethod.GET='GET';
 h.http.createHttp=()=>{const callbacks={};return {
  on(name,callback){callbacks[name]=callback;},destroy(){observed.destroyed=true;},
  async requestInStream(url,options){observed.url=url;observed.options=options;
   for(const part of [bytes.subarray(0,1),bytes.subarray(1,8),bytes.subarray(8)])callbacks.dataReceive(new Uint8Array(part).buffer);
   callbacks.dataEnd();return status;
  }
 };};
 return observed;
}
test('profile CDN download preserves complete ciphertext through fragmented arrival and uses its byte limit',async()=>{
 const h=harness(),bytes=Uint8Array.from({length:43},(_,i)=>(i*17)%256),observed=stream(h,bytes);
 assert.deepEqual(await h.transport.fetchProfileAvatar('profiles/account/object',43),bytes);
 assert.equal(observed.url,'http://127.0.0.1:18783/profiles/account/object');assert.equal(observed.options.maxLimit,43);
 assert.equal(observed.options.header,undefined);assert(observed.destroyed);
});
test('oversized, truncated and failed avatar downloads reject; unsafe paths never reach HTTP',async()=>{
 for(const [size,limit,status] of [[43,42,200],[27,43,200],[43,43,404]]){
  const h=harness(),observed=stream(h,new Uint8Array(size),status);
  await assert.rejects(()=>h.transport.fetchProfileAvatar('profiles/account/object',limit));assert(observed.destroyed);
 }
 const h=harness(),observed=stream(h,new Uint8Array(43));
 for(const value of ['../secret','/profiles/absolute','profiles//empty','https://outside.example/object'])await assert.rejects(()=>h.transport.fetchProfileAvatar(value,43));
 assert.equal(observed.url,null);
});
