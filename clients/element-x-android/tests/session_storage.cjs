'use strict';
// Execute the production ArkTS class with controllable OS credential failures.
const test=require('node:test'),assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path'),crypto=require('node:crypto');
const ts=require('C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');
const source=fs.readFileSync(path.resolve(__dirname,'../harmony/entry/src/main/ets/platform/MatrixClient.ets'),'utf8');
function environment(){
 const values=new Map(),calls=[];let failSessionWrite=false;
 const tag={ALIAS:1,RETURN_TYPE:2,SECRET:3,ACCESSIBILITY:4},name=query=>Buffer.from(query.get(tag.ALIAS)).toString();
 const missing=()=>Object.assign(new Error('Not found'),{code:24000002});
 const asset={Tag:tag,ReturnType:{ALL:0},Accessibility:{DEVICE_FIRST_UNLOCKED:0},
  async query(query){const key=name(query);if(!values.has(key))throw missing();return [new Map([[tag.SECRET,new Uint8Array(values.get(key))]])];},
  async add(query){const key=name(query);if(failSessionWrite&&key.startsWith('elementx.session.'))throw new Error('Credential storage unavailable');assert(!values.has(key));values.set(key,new Uint8Array(query.get(tag.SECRET)));},
  async update(query,change){const key=name(query);if(!values.has(key))throw missing();if(failSessionWrite)throw new Error('Credential storage unavailable');values.set(key,new Uint8Array(change.get(tag.SECRET)));},
  async remove(query){if(!values.delete(name(query)))throw missing();}
 };
 const native={async invoke(operation,...args){calls.push({operation,args:args.map(x=>x instanceof Uint8Array?new Uint8Array(x):x)});if(operation==='create')return 1;if(operation==='login')return new Uint8Array(Buffer.from('private-test-session'));}};
 const util={TextEncoder:class{encodeInto(value){return new Uint8Array(Buffer.from(value));}},TextDecoder:class{decodeWithStream(value){return Buffer.from(value).toString();}},Base64Helper:class{encodeToStringSync(value){return Buffer.from(value).toString('base64');}decodeSync(value){return new Uint8Array(Buffer.from(value,'base64'));}}};
 const crypt={createMd(){const hash=crypto.createHash('sha256');return {async update({data}){hash.update(data);},async digest(){return {data:new Uint8Array(hash.digest())};}};},createRandom(){return {async generateRandom(size){return {data:new Uint8Array(crypto.randomBytes(size))};}};}};
 const dependencies={'libmatrixclient.so':native,'@ohos.security.asset':asset,'@ohos.util':util,'@ohos.security.cryptoFramework':crypt};
 const exports={};new Function('exports','require',ts.transpileModule(source,{compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2020}}).outputText)(exports,name=>({default:dependencies[name]}));
 return {Client:exports.MatrixClient,values,calls,failWrites(){failSessionWrite=true;}};
}
test('cold restore reuses the exact encrypted store and key; a later account receives a new store',async()=>{
 const e=environment(),first=new e.Client();await first.open('/private','https://matrix.org');await first.login('alice','password');await first.close();
 const second=new e.Client();await second.open('/private','https://matrix.org');assert.equal(await second.restore(),true);
 const created=e.calls.filter(x=>x.operation==='create');assert.equal(created[0].args[0],created[1].args[0]);assert.deepEqual(created[0].args[2],created[1].args[2]);assert.equal(created[1].args[3],0);
 await second.logout();assert.equal(e.values.size,0);const third=new e.Client();await third.open('/private','https://matrix.org');assert.notEqual(e.calls.filter(x=>x.operation==='create').at(-1).args[0],created[0].args[0]);await third.close();assert.equal(e.values.size,0);
});
test('lost key never creates a replacement or opens the encrypted database',async()=>{
 const e=environment(),first=new e.Client();await first.open('/private','https://matrix.org');await first.login('alice','password');await first.close();
 for(const key of e.values.keys())if(key.startsWith('elementx.database.key.'))e.values.delete(key);
 const before=e.calls.length;await assert.rejects(new e.Client().open('/private','https://matrix.org'),/key is missing/);assert.equal(e.calls.length,before);assert.equal(e.values.size,1);
});
test('credential write failure revokes login, closes handle and removes the unused key',async()=>{
 const e=environment(),client=new e.Client();await client.open('/private','https://matrix.org');e.failWrites();await assert.rejects(client.login('alice','password'),/Credential storage unavailable/);
 assert.deepEqual(e.calls.map(x=>x.operation),['create','login','logout','close']);assert.equal(e.values.size,0);
});
test('existing persisted sessions cannot be overwritten by a second login',async()=>{
 const e=environment(),client=new e.Client();await client.open('/private','https://matrix.org');await client.login('alice','password');const count=e.calls.length;
 await assert.rejects(client.login('bob','password'),/Sign out/);assert.equal(e.calls.length,count);await client.logout();
});
