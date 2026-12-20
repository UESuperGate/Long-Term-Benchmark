'use strict';
const test=require('node:test'),assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path');
const ts=require(process.env.LTB_TYPESCRIPT||'C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');
const exportsSource={};new Function('exports','require',ts.transpileModule(fs.readFileSync(path.resolve(__dirname,'../harmony/entry/src/main/ets/core/CloudAuthentication.ts'),'utf8'),{compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2020}}).outputText)(exportsSource,()=>({}));
const {CloudAuthentication}=exportsSource;
const config={loginEndpoint:'https://wordpress.com/wp-login.php?action=login-endpoint',tokenEndpoint:'https://public-api.wordpress.com/oauth2/token',clientId:'client-fixture',clientSecret:'client-secret-fixture'};
function subject(responses,overrides={}){
 let text='';const calls=[];
 const storage={read:async()=>text,write:async value=>{text=value;}};
 const transport={exchange:async(url,method,headers,body)=>{calls.push({url,method,headers,params:Object.fromEntries(new URLSearchParams(body))});assert.ok(responses.length);return responses.shift();}};
 return {auth:new CloudAuthentication(transport,storage,{...config,...overrides}),storage,transport,calls,stored:()=>text};
}

test('23.6 keeps token endpoint, legacy OTP/SMS forms and the five-field Token parser',async()=>{
 const s=subject([
  {status:400,body:JSON.stringify({error:'needs_2fa'})},
  {status:400,body:JSON.stringify({error:'needs_2fa'})},
  {status:400,body:JSON.stringify({error:'invalid_otp'})},
  {status:200,body:JSON.stringify({access_token:'legacy-issued-token',blog_url:'',blog_id:'0',scope:'global',token_type:'bearer'})},
 ],{protocol:'fluxc-2.53.0'});
 assert.equal((await s.auth.authenticate('legacy-owner','legacy-password')).phase,'two_factor');
 assert.deepEqual(s.auth.snapshot().supportedAuthTypes,['authenticator','sms']);
 assert.equal(s.calls[0].url,config.tokenEndpoint);
 assert.deepEqual(s.calls[0].params,{username:'legacy-owner',password:'legacy-password',grant_type:'password',wpcom_supports_2fa:'true',client_id:config.clientId,client_secret:config.clientSecret});
 assert.equal((await s.auth.submitTwoFactor('',true)).phase,'two_factor');
 assert.deepEqual(s.calls[1].params,{username:'legacy-owner',password:'legacy-password',grant_type:'password',wpcom_supports_2fa:'true',wpcom_resend_otp:'true',client_id:config.clientId,client_secret:config.clientSecret});
 assert.equal((await s.auth.submitTwoFactor('000000')).errorCode,'invalid_otp');
 assert.ok(!('wpcom_supports_2fa' in s.calls[2].params)&&!('get_bearer_token' in s.calls[2].params));
 assert.equal((await s.auth.submitTwoFactor('123456')).phase,'authenticated');
 assert.equal(s.auth.accessToken(),'legacy-issued-token');
 assert.ok(!s.stored().includes('legacy-password'));
});

test('23.6 does not accept final-only response shapes or an incomplete legacy Token',async()=>{
 for(const reply of [{data:{bearer_token:'final-token'}},{access_token:'missing-legacy-fields'}]){
  const s=subject([{status:200,body:JSON.stringify(reply)}],{protocol:'fluxc-2.53.0'});
  await assert.rejects(s.auth.authenticate('owner','password'),/Cloud sign-in failed/);
  assert.equal(s.auth.snapshot().phase,'error');assert.equal(s.stored(),'null');
 }
});

test('cloud password sign-in uses original endpoint/form and persists only the returned token',async()=>{
 const s=subject([{status:200,body:JSON.stringify({data:{bearer_token:'actual-issued-token'}})}]);
 const result=await s.auth.authenticate('owner+name@example.test','password &= secret');
 assert.equal(result.phase,'authenticated');assert.equal(s.auth.accessToken(),'actual-issued-token');
 assert.equal(s.calls[0].url,config.loginEndpoint);assert.equal(s.calls[0].method,'POST');
 assert.deepEqual(s.calls[0].params,{username:'owner+name@example.test',password:'password &= secret',grant_type:'password',get_bearer_token:'true',wpcom_supports_2fa:'true',client_id:'client-fixture',client_secret:'client-secret-fixture'});
 assert.ok(!s.stored().includes('password')&&!s.stored().includes(config.clientSecret));
 assert.ok(!JSON.stringify(s.auth.snapshot()).includes('actual-issued-token'));
 const cold=new CloudAuthentication(s.transport,s.storage,config);assert.equal((await cold.restore()).phase,'authenticated');assert.equal(cold.accessToken(),'actual-issued-token');
 await cold.logout();assert.equal(s.stored(),'null');assert.throws(()=>cold.accessToken(),/Sign in/);
});

test('original two-factor challenge, bad OTP and explicit SMS retry keep the pending flow',async()=>{
 const s=subject([
  {status:200,body:JSON.stringify({data:{user_id:42,two_step_supported_auth_types:['authenticator','sms']}})},
  {status:400,body:JSON.stringify({error:'invalid_otp',error_description:'private marker'})},
  {status:200,body:JSON.stringify({data:{user_id:42,two_step_supported_auth_types:['authenticator','sms']}})},
  {status:200,body:JSON.stringify({access_token:'two-factor-issued-token'})},
 ]);
 const pending=await s.auth.authenticate('owner','private-password');assert.equal(pending.phase,'two_factor');assert.deepEqual(pending.supportedAuthTypes,['authenticator','sms']);
 assert.equal((await s.auth.submitTwoFactor('wrong')).errorCode,'invalid_otp');
 assert.equal((await s.auth.submitTwoFactor('',true)).phase,'two_factor');
 assert.equal((await s.auth.submitTwoFactor('123456')).phase,'authenticated');
 assert.equal(s.calls[1].url,config.tokenEndpoint);assert.equal(s.calls[1].params.wpcom_otp,'wrong');
 assert.equal(s.calls[2].params.wpcom_resend_otp,'true');assert.equal(s.calls[2].params.wpcom_otp,'');
 assert.ok(!JSON.stringify(s.auth.snapshot()).includes('private'));assert.ok(!s.stored().includes('private-password'));
});

test('late authentication after logout cannot write or revive the session',async()=>{
 let finish,started;const requested=new Promise(resolve=>{started=resolve;});
 let text='';const storage={read:async()=>text,write:async value=>{text=value;}};
 const auth=new CloudAuthentication({exchange:()=>{started();return new Promise(resolve=>{finish=resolve;});}},storage,config);
 const pending=auth.authenticate('owner','private-password');await requested;await auth.logout();
 finish({status:200,body:'{"access_token":"late-token"}'});
 await assert.rejects(pending,/authentication changed/);assert.equal(text,'null');assert.equal(auth.snapshot().phase,'credentials');
});

test('failed credentials clear an older durable token and never expose remote descriptions',async()=>{
 const s=subject([{status:200,body:'{"access_token":"old-token"}'},{status:400,body:'{"error":"unknown_secret_marker","error_description":"private-password"}'}]);
 await s.auth.authenticate('old-owner','first');await s.auth.authenticate('new-owner','second');
 assert.equal(s.auth.snapshot().phase,'error');assert.equal(s.auth.snapshot().errorCode,'authentication_failed');assert.equal(s.stored(),'null');
 assert.ok(!JSON.stringify(s.auth.snapshot()).includes('secret_marker'));
});

test('logout serializes secure clear after an in-progress token write',async()=>{
 let text='',releaseWrite,writeStarted,cleared=0;
 const started=new Promise(resolve=>{writeStarted=resolve;});
 const storage={read:async()=>text,write:async value=>{
  if(value!=='null'){writeStarted();await new Promise(resolve=>{releaseWrite=resolve;});}text=value;
 },clear:async()=>{cleared++;text='';}};
 const auth=new CloudAuthentication({exchange:async()=>({status:200,body:'{"access_token":"issued-token"}'})},storage,config);
 const pending=auth.authenticate('owner','fixture-password');await started;
 const signedOut=auth.logout();releaseWrite();
 await assert.rejects(pending,/authentication changed/);await signedOut;
 assert.equal(cleared,1);assert.equal(text,'');assert.equal(auth.snapshot().phase,'credentials');
});
