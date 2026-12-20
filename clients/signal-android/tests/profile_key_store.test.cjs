const fs=require('node:fs'),path=require('node:path'),assert=require('node:assert/strict'),test=require('node:test');
const ts=require('C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');
function harness(race=false) {
  const records=new Map(),borrowed=[],generated=[];
  const tags={ALIAS:1,RETURN_TYPE:2,SECRET:3,ACCESSIBILITY:4,CONFLICT_RESOLUTION:5};
  const owner=map=>Buffer.from(map.get(tags.ALIAS)).toString();
  const asset={Tag:tags,ReturnType:{ALL:1},Accessibility:{DEVICE_FIRST_UNLOCKED:1},ConflictResolution:{THROW_ERROR:1},
    async query(map){const saved=records.get(owner(map));if(!saved)throw Object.assign(new Error('missing'),{code:24000002});const copy=saved.slice();borrowed.push(copy);return [new Map([[tags.SECRET,copy]])];},
    async add(map){const id=owner(map);if(race){race=false;records.set(id,new Uint8Array(32).fill(91));throw new Error('concurrent creator');}assert(!records.has(id));records.set(id,map.get(tags.SECRET).slice());},
    async remove(map){records.delete(owner(map));},
  };
  const crypto={createRandom:()=>({async generateRandom(n){const bytes=new Uint8Array(n).fill(37);generated.push(bytes);return {data:bytes};}})};
  const util={TextEncoder:class{encodeInto(text){return new TextEncoder().encode(text);}}};
  const file=path.join(__dirname,'../harmony/entry/src/main/ets/platform/SignalProfileKeyStore.ets');
  const output=ts.transpileModule(fs.readFileSync(file,'utf8'),{compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2020}}).outputText;
  const exports={};new Function('exports','require',output)(exports,name=>({default:{'@ohos.security.asset':asset,'@ohos.security.cryptoFramework':crypto,'@ohos.util':util}[name]}));
  return {...exports,records,borrowed,generated};
}
const account='94ef51b4-6a21-4038-a7dc-93b834134bc4';

test('production registration advertises the stable access key and adopts it only after a valid account response',async()=>{
  const h=harness(),nodeCrypto=require('node:crypto'),bodies=[],accessCopies=[];
  let attempt=0;
  class Identity {
    async initialize(){return Buffer.alloc(33,5).toString('base64');}
    async initializeSignedPreKey(){return {id:7,publicKey:Buffer.alloc(33).toString('base64'),signature:Buffer.alloc(64).toString('base64')};}
    async initializeKyberPreKey(){return {id:8,publicKey:Buffer.alloc(1569).toString('base64'),signature:Buffer.alloc(64).toString('base64')};}
  }
  const modules={
    './LocalIdentity':{LocalIdentity:Identity},'./SignalProfileKeyStore':h,
    '@ohos.util':{default:{TextEncoder:class {encodeInto(text){return new TextEncoder().encode(text);}},
      Base64Helper:class {encodeToStringSync(bytes){return Buffer.from(bytes).toString('base64');}}}},
    'libsignalprobe.so':{default:{deriveProfileAccessKey(key){
      const cipher=nodeCrypto.createCipheriv('aes-256-gcm',key,Buffer.alloc(12));
      const access=Uint8Array.from(cipher.update(Buffer.alloc(16)));cipher.final();accessCopies.push(access);return access;
    }}},
    '@ohos.net.http':{default:{RequestMethod:{POST:'POST'},HttpDataType:{STRING:'STRING'},createHttp(){return {
      async request(url,options){assert(url.endsWith('/v1/registration'));bodies.push(JSON.parse(options.extraData));
        return ++attempt===1 ? {responseCode:500,result:'{}'} : {responseCode:200,result:JSON.stringify({uuid:account,
          pni:'a18c30ef-0876-4bae-a5a0-9b420b603743',number:'+12025550132',storageCapable:false})};},destroy(){},
    };}}},
  };
  const file=path.join(__dirname,'../harmony/entry/src/main/ets/platform/RegistrationTransport.ets');
  const compiled=ts.transpileModule(fs.readFileSync(file,'utf8'),{compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2020}}).outputText;
  const exports={};new Function('exports','require',compiled)(exports,name=>modules[name]||{});
  const origin='http://127.0.0.1:18783',session={id:'fixture_session',verified:true};
  const credentials={number:'+12025550132',password:'test-password',registrationId:1,pniRegistrationId:2};
  await assert.rejects(new exports.RegistrationTransport(origin).register(session,credentials,'/fixture'),/registration failed/);
  const finalStore=new h.SignalProfileKeyStore(origin,account);
  await assert.rejects(finalStore.withKey(false,async()=>{}),/missing/);
  await new exports.RegistrationTransport(origin).register(session,credentials,'/fixture');
  assert.equal(bodies.length,2);assert.equal(h.generated.length,1);
  assert.equal(bodies[0].accountAttributes.unidentifiedAccessKey,bodies[1].accountAttributes.unidentifiedAccessKey);
  assert.equal(Buffer.from(bodies[1].accountAttributes.unidentifiedAccessKey,'base64').length,16);
  await finalStore.withKey(false,async key=>{assert(key.every(x=>x===37));});
  assert(accessCopies.every(key=>key.every(x=>x===0)));
  assert(h.borrowed.every(key=>key.every(x=>x===0)));
});

test('registration survives request failure and cold owner handoff without changing the profile key',async()=>{
  const h=harness(),origin='https://fixture.example',number='+12025550132';
  let before;
  await assert.rejects(h.SignalProfileKeyStore.forRegistration(origin,number).withKey(true,async key=>{
    before=key.slice();throw new Error('request timed out after service commit');
  }),/request timed out/);
  const final=new h.SignalProfileKeyStore(origin,account);
  for(let retry=0;retry<2;retry++) {
    await h.SignalProfileKeyStore.forRegistration(origin,number).withKey(true,async key=>{
      assert.deepEqual(key,before);await final.adoptRegisteredKey(key);
    });
  }
  assert.deepEqual(await final.withKey(false,async key=>key.slice()),before);
  assert.equal(h.generated.length,1);
  await h.SignalProfileKeyStore.forRegistration(origin,'+12025550133').withKey(true,async()=>{});
  assert.equal(h.records.size,3);assert.equal(h.generated.length,2);
  await h.SignalProfileKeyStore.forRegistration(origin,number).remove();
  assert.deepEqual(await final.withKey(false,async key=>key.slice()),before);
  assert(h.borrowed.every(key=>key.every(x=>x===0)));
  assert.throws(()=>h.SignalProfileKeyStore.forRegistration(origin,account),/Invalid Signal profile key owner/);
  assert.throws(()=>new h.SignalProfileKeyStore(origin,number),/Invalid Signal profile key owner/);
});

test('registration key adoption snapshots its input, stays stable and never generates a replacement',async()=>{
  const h=harness(),store=new h.SignalProfileKeyStore('https://fixture.example',account);
  const input=new Uint8Array(32).fill(42),original=input.slice();
  const pending=store.adoptRegisteredKey(input);input.fill(91);await pending;
  assert.equal(await store.withKey(false,async key=>key[0]),42);
  await store.adoptRegisteredKey(original);
  assert(input.every(x=>x===91));assert(original.every(x=>x===42));
  assert.equal(h.generated.length,0);assert(h.borrowed.every(key=>key.every(x=>x===0)));
});

test('registration cannot overwrite another stable profile key and the caller retains its bytes',async()=>{
  const h=harness(),store=new h.SignalProfileKeyStore('https://fixture.example',account);
  await store.adoptRegisteredKey(new Uint8Array(32).fill(7));
  const different=new Uint8Array(32).fill(8);
  await assert.rejects(store.adoptRegisteredKey(different),/differs from the registered key/);
  assert.equal(await store.withKey(false,async key=>key[0]),7);
  assert(different.every(x=>x===8));assert(h.borrowed.every(key=>key.every(x=>x===0)));
  await assert.rejects(store.adoptRegisteredKey(new Uint8Array(31)),/Invalid registered/);
});

test('a cross-process registration race accepts only the same winning key',async()=>{
  const matching=harness(true),first=new matching.SignalProfileKeyStore('https://fixture.example',account);
  await first.adoptRegisteredKey(new Uint8Array(32).fill(91));
  assert.equal(await first.withKey(false,async key=>key[0]),91);
  const conflicting=harness(true),second=new conflicting.SignalProfileKeyStore('https://fixture.example',account);
  await assert.rejects(second.adoptRegisteredKey(new Uint8Array(32).fill(92)),/differs from the registered key/);
  assert([...conflicting.records.values()][0].every(x=>x===91));
  assert(conflicting.borrowed.every(key=>key.every(x=>x===0)));
});
test('concurrent profile consumers share one stable OS key and clear borrowed bytes only after settlement',async()=>{
  const h=harness(),store=new h.SignalProfileKeyStore('https://fixture.example',account);
  let release;const gate=new Promise(resolve=>release=resolve);let retained;
  const first=store.withKey(true,async key=>{retained=key;await gate;assert(key.every(x=>x===37));return key[0];});
  let secondRan=false;
  const second=new h.SignalProfileKeyStore('https://fixture.example',account).withKey(true,async key=>{secondRan=true;return key[0];});
  await new Promise(resolve=>setImmediate(resolve));assert.equal(secondRan,false);assert(retained.every(x=>x===37));release();
  assert.deepEqual(await Promise.all([first,second]),[37,37]);assert.equal(h.generated.length,1);
  assert(retained.every(x=>x===0));assert(h.borrowed.every(key=>key.every(x=>x===0)));
  assert([...h.records.values()][0].every(x=>x===37));
});
test('a cross-process creation race uses the winning key and clears losing generated material',async()=>{
  const h=harness(true),store=new h.SignalProfileKeyStore('https://fixture.example',account);
  assert.equal(await store.withKey(true,async key=>key[0]),91);
  assert(h.generated[0].every(x=>x===0));assert(h.borrowed[0].every(x=>x===0));
  assert([...h.records.values()][0].every(x=>x===91));
});
test('consumer failure clears its copy and removal is isolated to one service/account',async()=>{
  const h=harness(),one=new h.SignalProfileKeyStore('https://one.example',account),two=new h.SignalProfileKeyStore('https://two.example',account);
  await assert.rejects(one.withKey(false,async()=>{}),/missing/);
  let retained;await assert.rejects(one.withKey(true,async key=>{retained=key;throw new Error('failure');}),/failure/);
  assert(retained.every(x=>x===0));await two.withKey(true,async key=>key[0]);assert.equal(h.records.size,2);
  await one.remove();assert.equal(h.records.size,1);assert.equal(await two.withKey(false,async key=>key[0]),37);
});
