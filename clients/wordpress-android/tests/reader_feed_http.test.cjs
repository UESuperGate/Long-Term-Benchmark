'use strict';
const test=require('node:test'),assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path');
const ts=require(process.env.LTB_TYPESCRIPT||'C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');
function fixture(){
 let phase='credentials',version=1,identity='id:7',reply={status:200,body:'{}'},deferred=null;const calls=[];
 const exports={};new Function('exports','require',ts.transpileModule(fs.readFileSync(path.resolve(__dirname,'../harmony/entry/src/main/ets/platform/ReaderFeedHttp.ets'),'utf8'),{compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2020}}).outputText)(exports,name=>{
  assert.equal(name,'./WordPressHttp');return{WordPressHttp:class{async exchange(url,method,headers){calls.push({kind:'guest',url,method,headers});return deferred?await deferred:reply;}}};
 });
 const auth={snapshot:()=>({phase}),sessionVersion:()=>version},api={accountKey:()=>identity,async get(url){calls.push({kind:'authenticated',url});return deferred?await deferred:reply;}};
 return{http:new exports.NativeReaderFeedHttp(auth,api,'https://public-api.wordpress.com/'),calls,
  signIn(){phase='authenticated';version++;},signOut(){phase='credentials';version++;},setIdentity(value){identity=value;},defer(value){deferred=value;}};
}
test('guest Reader sends an ordinary public GET with no bearer or self-hosted credentials',async()=>{
 const f=fixture();assert.equal(f.http.accountKey(),'guest:1');await f.http.get('/rest/v1.2/read/following?number=20');
 assert.deepEqual(f.calls,[{kind:'guest',url:'https://public-api.wordpress.com/rest/v1.2/read/following?number=20',method:'GET',headers:{Accept:'application/json'}}]);
});
test('authenticated Reader reuses the actual CloudRest token/401 binding path',async()=>{
 const f=fixture();f.signIn();assert.equal(f.http.accountKey(),'id:7');await f.http.get('/rest/v1.3/read/menu?locale=zh');
 assert.deepEqual(f.calls,[{kind:'authenticated',url:'/rest/v1.3/read/menu?locale=zh'}]);assert.throws(()=>f.http.checkContext('guest:1'));
});
test('sign-in and sign-out invalidate deferred Reader replies before their caller can cache them',async()=>{
 for(const startAuthenticated of [false,true]){
  const f=fixture();if(startAuthenticated)f.signIn();let release;f.defer(new Promise(resolve=>{release=resolve;}));const pending=f.http.get('/rest/v1.2/read/following');
  if(startAuthenticated)f.signOut();else f.signIn();release({status:200,body:'{}'});await assert.rejects(pending,/Reader account changed/);
 }
});
test('an identity binding change also invalidates same-version authenticated response',async()=>{
 const f=fixture();f.signIn();let release;f.defer(new Promise(resolve=>{release=resolve;}));const pending=f.http.get('/rest/v1.2/read/following');f.setIdentity('id:8');release({status:200,body:'{}'});await assert.rejects(pending,/Reader account changed/);
});
test('Reader routes stay within the configured API origin, rejecting traversal and fragment/header injection',async()=>{
 const f=fixture();for(const route of ['https://other.example/read/following','/rest/v1.2/../me','/rest/v1.2/%2e%2e/me','/rest/v1.2/read#fragment','/rest/v1.2/read\r\nCookie:private'])await assert.rejects(f.http.get(route));assert.equal(f.calls.length,0);
});
