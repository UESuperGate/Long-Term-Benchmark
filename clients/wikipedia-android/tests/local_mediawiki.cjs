'use strict';
// Real vendor MediaWiki integration. Never contacts public edit endpoints.
const fs=require('node:fs'),path=require('node:path'),assert=require('node:assert/strict'),crypto=require('node:crypto');
const ts=require(process.env.LTB_TYPESCRIPT || 'C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');
const root=path.resolve(__dirname,'../../..'),source=path.resolve(__dirname,'../harmony/entry/src/main/ets/core'),cache=new Map();
function load(name){if(cache.has(name))return cache.get(name);const exports={};cache.set(name,exports);new Function('exports','require',ts.transpileModule(fs.readFileSync(path.join(source,name+'.ts'),'utf8'),{compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2020}}).outputText)(exports,d=>load(d.replace('./','')));return exports;}
const out=path.resolve(process.argv[2] || '');if(process.argv.length!==3)throw Error('Provide a new evidence directory');
fs.mkdirSync(out,{recursive:false});fs.copyFileSync(__filename,path.join(out,'test-source.cjs'));
const report={schemaVersion:1,kind:'real-vendor-service-integration',agentResult:false,nativeUI:false,origin:'http://127.0.0.1:18765',steps:[],passed:false,sourceHashes:{}};
for(const name of fs.readdirSync(source).filter(n=>n.endsWith('.ts')))report.sourceHashes[name]=crypto.createHash('sha256').update(fs.readFileSync(path.join(source,name))).digest('hex');
const {MediaWiki}=load('MediaWiki'),{CookieJar}=load('CookieJar'),jar=new CookieJar();
const transport={async request(url,method='GET',body=''){
  assert.equal(new URL(url).origin,report.origin,'Integration must stay on loopback');
  const response=await fetch(url,{method,headers:{'User-Agent':'LTB-private-integration/1.0',Cookie:jar.header(url),...(method==='POST'?{'Content-Type':'application/x-www-form-urlencoded'}:{})},body:method==='POST'?body:undefined,redirect:'error',signal:AbortSignal.timeout(30000)});
  for(const line of response.headers.getSetCookie())jar.accept(url,line);
  return {status:response.status,body:await response.text()};
},async clearSession(){jar.clear();}};
const api=new MediaWiki(transport,report.origin);
async function step(name,fn){const detail=await fn();report.steps.push({name,passed:true,...detail});fs.writeFileSync(path.join(out,'report.json'),JSON.stringify(report,null,2));console.log('PASS '+name);}
(async()=>{
 const password=fs.readFileSync(path.join(root,'_sources/integration-services/private/mediawiki-admin-password.txt'),'utf8').trim(),username='MigrationAdmin';
 await step('anonymous',async()=>{assert.equal((await api.user('en')).anonymous,true);});
 await step('incorrect-password',async()=>{const result=await api.authenticate('en',{username,password:'deliberately-wrong-private-test-password'});assert.equal(result.status,'FAIL');assert.equal((await api.user('en')).anonymous,true);return {status:result.status};});
 await step('password-login',async()=>{const result=await api.authenticate('en',{username,password});assert.equal(result.status,'PASS');const user=await api.user('en');assert.equal(user.name,username);assert.equal(user.anonymous,false);return {username:user.name,userId:user.id};});
 await step('cookie-session-restoration',async()=>{const restored=new CookieJar();restored.restore(jar.serialize());assert.ok(restored.header(report.origin+'/w/api.php'));jar.restore(restored.serialize());assert.equal((await api.user('en')).name,username);});
 const page={language:'en',title:'Migration integration '+Date.now()},text='Private integration fixture.\n\n== Reading ==\nOriginal section.\n\n== Offline ==\nResource section.\n';let revision=0;
 await step('create-page',async()=>{const result=await api.submitEdit(page,text,'Private migration regression',0);assert.ok(result.revision>0);revision=result.revision;assert.equal((await api.editSource(page)).text,text.trimEnd());return {title:page.title,revision};});
 await step('section-edit-roundtrip',async()=>{const sections=await api.editSections(page);assert.equal(sections.length,2);const before=await api.editSource(page,'1');assert.match(before.text,/Original section/);const result=await api.submitEdit(page,before.text.replace('Original section.','Updated section.'),'Private section regression',before.revision,'1');revision=result.revision;const after=await api.editSource(page);assert.match(after.text,/Updated section/);assert.match(after.text,/Resource section/);return {revision};});
 await step('watch-and-unwatch',async()=>{await api.watch(page);assert.equal((await api.watchStatus(page)).watched,true);await api.watch(page,true);assert.equal((await api.watchStatus(page)).watched,false);});
 await step('history-and-contributions',async()=>{const history=await api.revisions(page);assert.ok(history.length>=2);assert.equal(history[0].revid,revision);const contributions=await api.contributions('en',username);assert.ok(contributions.items.some(item=>item.title===page.title));return {revisions:history.length};});
 await step('revision-details-and-undo',async()=>{
   const before=await api.editSource(page),changed=await api.submitEdit(page,before.text+'\nTemporary undo target.','Private undo fixture',before.revision);
   const context=await api.revisionContext('en',changed.revision);assert.equal(context.page.title,page.title);assert.equal(context.latest,changed.revision);assert.equal(context.user.name,username);assert.ok(context.rights.includes('rollback'));
   const undone=await api.undoRevision(page,changed.revision,username,'Private undo regression');assert.ok(undone.revision>changed.revision);assert.equal((await api.editSource(page)).text,before.text);revision=undone.revision;
   await assert.rejects(api.thankRevision('en',revision),/invalidrecipient|selfthank/);return {revision,ownThanksRejected:true};
 });
 await step('logout-clears-client-session',async()=>{const old=jar.serialize();await api.logout('en');assert.equal(jar.header(report.origin+'/w/api.php'),'');assert.equal((await api.user('en')).anonymous,true);jar.restore(old);const oldRememberedCookiesStillAuthenticate=!(await api.user('en')).anonymous;jar.clear();return {oldRememberedCookiesStillAuthenticate,globalSessionRevocationVerified:false};});
 await step('anonymous-write-rejected',async()=>{await assert.rejects(api.submitEdit(page,'Must not be stored','Private negative regression',revision),/assertuserfailed/);assert.match((await api.editSource(page)).text,/Updated section/);});
 await step('registration-and-new-account-login',async()=>{
   const info=await api.registrationInfo('en'),newName='MigrationUser'+Date.now(),newPassword=crypto.randomBytes(24).toString('hex');
   // This private wiki intentionally uses ConfirmEdit's own SimpleCaptcha.
   // Its actual text must reach the UI model; no server challenge is replaced.
   assert.equal(info.challenge.kind,'captcha');assert.equal(info.challenge.imageUrl,'');
   const match=/^(\d+)\s*([+−-])\s*(\d+)\s*=/.exec(info.challenge.question);assert.ok(match,'Expected local SimpleCaptcha math question');
   const answer=String(Number(match[1])+(match[2]==='+'?1:-1)*Number(match[3]));
   assert.equal(await api.register('en',{username:newName,password:newPassword,retype:newPassword,token:info.token,captchaId:info.challenge.captchaId,captchaWord:answer}),newName);
   const result=await api.authenticate('en',{username:newName,password:newPassword});assert.equal(result.status,'PASS');assert.equal((await api.user('en')).name,newName);
   const notifications=await api.notifications('en');assert.ok(notifications.items.length,'Echo must produce its real new-user welcome notification');const notification=notifications.items[0];
   await api.markNotifications('en',[notification.id],true,notification.wiki);assert.equal((await api.notifications('en')).items.find(n=>n.id===notification.id).read,true);
   await api.markNotifications('en',[notification.id],false,notification.wiki);assert.equal((await api.notifications('en')).items.find(n=>n.id===notification.id).read,false);
   const before=await api.editSource(page),target=(await api.revisions(page))[0];
   await api.thankRevision('en',target.revid);
   const changed=await api.submitEdit(page,before.text+'\nTemporary rollback target.','Private rollback fixture',before.revision);
   const ordinary=await api.revisionContext('en',changed.revision);assert.equal(ordinary.rights.includes('rollback'),false);
   await api.logout('en');assert.equal((await api.authenticate('en',{username,password})).status,'PASS');
   const rollback=await api.rollbackRevision(page,newName);assert.ok(rollback.revision>changed.revision);assert.equal((await api.editSource(page)).text,before.text);
   await api.watch(page);
   await api.logout('en');assert.equal((await api.authenticate('en',{username:newName,password:newPassword})).status,'PASS');
   const native=await api.submitEdit(page,before.text+'\nNative undo target.','Private native revision fixture',rollback.revision);
   fs.writeFileSync(path.join(out,'native-revision-fixture.json'),JSON.stringify({title:page.title,revision:native.revision,parent:rollback.revision,author:newName,originalText:before.text,changedText:before.text+'\nNative undo target.'},null,2));
   await api.logout('en');return {thanksAccepted:true,rollbackRevision:rollback.revision,ordinaryRollbackRight:false,username:newName,captcha:'real-local-SimpleCaptcha',echoNotificationId:notification.id,echoReadUnreadRoundtrip:true};
 });
 report.passed=true;
})().catch(error=>{report.error=String(error.message).replace(/(?:token|password|cookie)=[^\s&]+/gi,'credential=[redacted]');process.exitCode=1;console.error(report.error);}).finally(()=>fs.writeFileSync(path.join(out,'report.json'),JSON.stringify(report,null,2)));
