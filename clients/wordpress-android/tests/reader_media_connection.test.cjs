'use strict';
const test=require('node:test'),assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path');
const ts=require(process.env.LTB_TYPESCRIPT||'C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');
const base=path.resolve(__dirname,'../harmony/entry/src/main/ets/core'),cache=new Map();
function load(file){if(cache.has(file))return cache.get(file);const out={};cache.set(file,out);new Function('exports','require',ts.transpileModule(fs.readFileSync(file,'utf8'),{compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2020}}).outputText)(out,name=>{const target=path.resolve(path.dirname(file),name);return load(fs.existsSync(target+'.ts')?target+'.ts':target+'.ets');});return out;}
const {readerMediaConnection}=load(path.join(base,'ReaderMediaConnection.ts'));
const profile={origin:'https://private.files.wordpress.com',proxyUrl:'http://127.0.0.1:18890',certificateAuthorityPem:'-----BEGIN CERTIFICATE-----\npublic-ca\n-----END CERTIFICATE-----'};
test('default assembly does not install proxy/CA or consult external inputs',()=>{
 assert.equal(readerMediaConnection('https://private.files.wordpress.com/image.png',{origin:'',proxyUrl:'',certificateAuthorityPem:''}),undefined);
});
test('actual default platform factory keeps its canonical media profile disabled',()=>{
 const {readerMediaNetwork}=load(path.resolve(base,'../platform/ReaderMediaNetwork.ets'));
 assert.equal(readerMediaNetwork('https://private.files.wordpress.com/image.png'),undefined);
 assert.equal(readerMediaNetwork('https://cdn.example/image.png'),undefined);
});
test('only exact logical origin gets its declared local CONNECT and CA',()=>{
 assert.deepEqual(readerMediaConnection('https://private.files.wordpress.com:443/image.png',profile),{proxyUrl:profile.proxyUrl,certificateAuthorityPem:profile.certificateAuthorityPem});
 for(const url of ['http://private.files.wordpress.com/image.png','https://private.files.wordpress.com:444/image.png','https://cdn.example/image.png','https://private.files.wordpress.com.evil.example/image.png'])assert.equal(readerMediaConnection(url,profile),undefined);
});
test('incomplete trust and private-key/remote-proxy inputs are refused rather than skipping validation',()=>{
 for(const overrides of [{certificateAuthorityPem:''},{certificateAuthorityPem:profile.certificateAuthorityPem+'PRIVATE KEY'},{proxyUrl:'http://remote.example:18890'},{origin:'https://user:password@private.files.wordpress.com'},{proxyUrl:'http://127.0.0.1:99999'}])assert.throws(()=>readerMediaConnection(profile.origin,{...profile,...overrides}),/connection assembly/);
});
