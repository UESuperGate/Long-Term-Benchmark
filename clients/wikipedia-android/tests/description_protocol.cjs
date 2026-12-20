'use strict';
// Real vendor MediaWiki English short-description protocol. Never contacts public edit endpoints.
const fs=require('node:fs'),path=require('node:path'),assert=require('node:assert/strict'),crypto=require('node:crypto');
const ts=require(process.env.LTB_TYPESCRIPT || 'C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');
const root=path.resolve(__dirname,'../../..'),source=path.resolve(__dirname,'../harmony/entry/src/main/ets/core'),cache=new Map();
function load(name){if(cache.has(name))return cache.get(name);const exports={};cache.set(name,exports);new Function('exports','require',ts.transpileModule(fs.readFileSync(path.join(source,name+'.ts'),'utf8'),{compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2020}}).outputText)(exports,d=>load(d.replace('./','')));return exports;}
const out=path.resolve(process.argv[2] || '');if(process.argv.length!==3)throw Error('Provide a new evidence directory');
fs.mkdirSync(out,{recursive:false});fs.copyFileSync(__filename,path.join(out,'test-source.cjs'));
const report={schemaVersion:1,kind:'real-vendor-service-integration',agentResult:false,nativeUI:false,origin:'http://127.0.0.1:18765',feature:'english-short-description',steps:[],passed:false,sourceHashes:{}};
for(const name of fs.readdirSync(source).filter(n=>n.endsWith('.ts')))report.sourceHashes[name]=crypto.createHash('sha256').update(fs.readFileSync(path.join(source,name))).digest('hex');
const {MediaWiki}=load('MediaWiki'),{CookieJar}=load('CookieJar'),{Library}=load('Library'),{localDescription,descriptionEditable,validateDescription,updateShortDescription}=load('Descriptions');
class Disk{constructor(){this.value='';}async read(){return this.value;}async write(text){this.value=text;}}
const jar=new CookieJar();
const transport={async request(url,method='GET',body=''){
  assert.equal(new URL(url).origin,report.origin,'Integration must stay on loopback');
  const response=await fetch(url,{method,headers:{'User-Agent':'LTB-private-integration/1.0',Cookie:jar.header(url),...(method==='POST'?{'Content-Type':'application/x-www-form-urlencoded'}:{})},body:method==='POST'?body:undefined,redirect:'error',signal:AbortSignal.timeout(30000)});
  for(const line of response.headers.getSetCookie())jar.accept(url,line);
  return {status:response.status,body:await response.text()};
},async clearSession(){jar.clear();}};
const api=new MediaWiki(transport,report.origin);
async function csrfToken(){
  const reply=await transport.request(report.origin+'/w/api.php?action=query&meta=tokens&type=csrf&format=json&formatversion=2');
  const token=JSON.parse(reply.body).query?.tokens?.csrftoken;assert.ok(token&&token!=='+\\');return token;
}
async function step(name,fn){const detail=await fn();report.steps.push({name,passed:true,...(detail||{})});fs.writeFileSync(path.join(out,'report.json'),JSON.stringify(report,null,2));console.log('PASS '+name);}
(async()=>{
  const password=fs.readFileSync(path.join(root,'_sources/integration-services/private/mediawiki-admin-password.txt'),'utf8').trim(),username='MigrationAdmin';
  assert.equal(localDescription('en'),true);
  assert.equal(validateDescription('Third planet from the Sun','en').error,'');
  await step('password-login',async()=>{
    const result=await api.authenticate('en',{username,password});
    assert.equal(result.status,'PASS');
    const user=await api.user('en');
    assert.equal(user.name,username);
    assert.equal(user.anonymous,false);
    return {username:user.name,userId:user.id};
  });
  const page={language:'en',title:'Description protocol '+Date.now()};
  const initial='{{Short description|Old planet}}\nLead paragraph for private description regression.\n';
  let revision=0;
  await step('create-english-page',async()=>{
    const created=await api.submitEdit(page,initial,'Private description fixture',0);
    assert.ok(created.revision>0);revision=created.revision;
    const sourceText=await api.editSource(page,'0');
    assert.match(sourceText.text,/Short description\|Old planet/);
    return {title:page.title,revision};
  });
  const summary={title:page.title,displayTitle:page.title,description:'Old planet',extract:'',thumbnail:null,originalImage:null,timestamp:'',namespace:0,type:'standard',descriptionSource:'local'};
  assert.equal(descriptionEditable('en',summary),true);
  await step('description-context-permission',async()=>{
    const context=await api.descriptionContext(page);
    assert.equal(context.language,'en');
    assert.equal(context.site,'enwiki');
    assert.equal(context.revision,revision);
    assert.match(context.text,/Short description\|Old planet/);
    return {site:context.site,language:context.language,revision:context.revision};
  });
  await step('publish-short-description-section-0',async()=>{
    const next='Third planet from the Sun';
    const outcome=await api.submitDescription(page,next,'',summary);
    assert.ok(outcome.revision>revision);revision=outcome.revision;
    const after=await api.editSource(page,'0');
    assert.equal(updateShortDescription('{{Short description|Old planet}}\nLead',next),'{{Short description|'+next+'}}\nLead');
    assert.match(after.text,/\{\{Short description\|Third planet from the Sun\}\}/);
    assert.match(after.text,/Lead paragraph for private description regression/);
    assert.doesNotMatch(after.text,/Old planet/);
    const history=await api.revisions(page);
    assert.equal(history[0].revid,revision);
    assert.match(history[0].comment||'',/Updated short description/);
    return {revision,summary:'Updated short description'};
  });
  await step('protected-page-keeps-draft',async()=>{
    const disk=new Disk(),library=new Library(disk);await library.open();
    const draftText='Draft retained planet',draft={language:'en',title:page.title,text:draftText,original:'Old planet',comment:'',modified:Date.now()};
    await library.saveDescriptionDraft(draft);
    // Protect against non-sysop edits, then verify as a newly registered ordinary account.
    const token=await csrfToken();
    const protectBody=new URLSearchParams({action:'protect',title:page.title,protections:'edit=sysop|move=sysop',expiry:'infinite',reason:'Private description negative fixture',token,format:'json',formatversion:'2'}).toString();
    const protectJson=JSON.parse((await transport.request(report.origin+'/w/api.php','POST',protectBody)).body);
    assert.ok(protectJson.protect,'Page protection must succeed on private wiki');
    await api.logout('en');
    const info=await api.registrationInfo('en'),newName='DescUser'+Date.now(),newPassword=crypto.randomBytes(24).toString('hex');
    const match=/^(\d+)\s*([+−-])\s*(\d+)\s*=/.exec(info.challenge.question);assert.ok(match,'Expected local SimpleCaptcha math question');
    const answer=String(Number(match[1])+(match[2]==='+'?1:-1)*Number(match[3]));
    assert.equal(await api.register('en',{username:newName,password:newPassword,retype:newPassword,token:info.token,captchaId:info.challenge.captchaId,captchaWord:answer}),newName);
    assert.equal((await api.authenticate('en',{username:newName,password:newPassword})).status,'PASS');
    await assert.rejects(api.submitDescription(page,'Must not publish','',{...summary,description:'Third planet from the Sun'}),/protectedpage|permissiondenied|cascadeprotected|protected/);
    const reopened=new Library(disk);await reopened.open();
    assert.equal(reopened.snapshot().descriptionDrafts[0].text,draftText);
    await reopened.removeDescriptionDraft(page);
    assert.deepEqual(reopened.snapshot().descriptionDrafts||[],[]);
    return {draftRetained:true,protectionApplied:true,ordinaryUser:newName};
  });
  report.passed=true;
})().catch(error=>{report.error=String(error&&error.message||error).replace(/(?:token|password|cookie)=[^\s&]+/gi,'credential=[redacted]');process.exitCode=1;console.error(report.error);}).finally(()=>fs.writeFileSync(path.join(out,'report.json'),JSON.stringify(report,null,2)));
