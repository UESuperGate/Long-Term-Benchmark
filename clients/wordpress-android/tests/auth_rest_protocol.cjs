'use strict';
// Real self-hosted WordPress cookie+nonce REST auth against the production SiteRest helpers.
const fs=require('fs'),path=require('path'),assert=require('assert/strict'),crypto=require('crypto'),http=require('http'),https=require('https'),{URL}=require('url');
const ts=require('C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');
const root=path.resolve(__dirname,'..'),sourceDir=path.join(root,'harmony/entry/src/main/ets/core');
const out=path.resolve(process.argv[2]);fs.mkdirSync(out,{recursive:false});
const password=fs.readFileSync(path.resolve(root,'../../_sources/integration-services/private/wordpress-admin-password.txt'),'utf8').trim();
const site='http://127.0.0.1:18767/blog';
function load(name){const exports={};new Function('exports','require',ts.transpileModule(fs.readFileSync(path.join(sourceDir,name+'.ts'),'utf8'),{compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2020}}).outputText)(exports,request=>{const local=String(request).replace(/^\.\//,'');if(local==='WordPress'||local==='XmlRpc'||local==='SiteRest')return load(local);throw new Error('Unexpected import '+request);});return exports;}
const {siteRestUrl,requestRestNonce,authenticatedSiteRest}=load('SiteRest');
function exchange(url,method,headers,body){return new Promise((resolve,reject)=>{
  const target=new URL(url),lib=target.protocol==='https:'?https:http;
  const payload=body===undefined?undefined:Buffer.isBuffer(body)?body:Buffer.from(String(body));
  const request=lib.request({protocol:target.protocol,hostname:target.hostname,port:target.port,path:target.pathname+target.search,method,headers:{...headers,...(payload?{'Content-Length':String(payload.length)}:{})}},response=>{
    const chunks=[];response.on('data',chunk=>chunks.push(chunk));response.on('end',()=>{
      const raw=response.headers['set-cookie'];
      resolve({status:response.statusCode||0,body:Buffer.concat(chunks).toString('utf8'),location:response.headers.location||'',headers:Object.fromEntries(Object.entries(response.headers).map(([key,value])=>[key,Array.isArray(value)?value.join(', '):String(value||'')])),cookies:raw?Array.isArray(raw)?raw:[raw]:[]});
    });
  });
  request.on('error',reject);request.setTimeout(60000,()=>request.destroy(new Error('timeout')));if(payload)request.write(payload);request.end();
});}
const report={passed:false,agentResult:false,nativeUi:false,kind:'production-protocol-real-vendor-service',site,auth:'cookie-nonce',sourceSha256:crypto.createHash('sha256').update(fs.readFileSync(path.join(sourceDir,'SiteRest.ts'))).digest('hex'),steps:[]};
function step(name,extra={}){report.steps.push({name,passed:true,...extra});}
(async()=>{
 try{
  const anonymous=await exchange(siteRestUrl(site,'/wp/v2/users/me'),'GET',{'User-Agent':'WordPressHarmony/23.6'},undefined);
  assert.equal(anonymous.status,401);step('unauthenticated-users-me-rejected',{status:anonymous.status});
  const bad=await requestRestNonce({exchange},site,'MigrationAdmin','wrong-private-password').then(()=>{throw new Error('expected auth failure');},error=>({message:String(error.message||error)}));
  assert.match(bad.message,/refused these credentials|did not redirect|invalid REST nonce|REST nonce request failed/i);step('invalid-credentials-rejected');
  const session=await requestRestNonce({exchange},site,'MigrationAdmin',password);
  assert.match(session.nonce,/^[0-9a-zA-Z]{2,}$/);assert.ok(session.cookie.includes('wordpress_logged_in_'));step('cookie-nonce-acquired',{nonceLength:session.nonce.length});
  const me=await authenticatedSiteRest({exchange},session,'/wp/v2/users/me');
  assert.equal(me.status,200);const profile=JSON.parse(me.body);assert.equal(profile.slug,'migrationadmin');step('authenticated-users-me',{userId:profile.id,responseSha256:crypto.createHash('sha256').update(me.body).digest('hex')});
  const created=await authenticatedSiteRest({exchange},session,'/wp/v2/posts',{method:'POST',body:JSON.stringify({title:'Auth REST '+Date.now(),content:'<!-- wp:paragraph --><p>Authenticated REST roundtrip 中文.</p><!-- /wp:paragraph -->',status:'draft'})});
  assert.ok(created.status===200||created.status===201);const post=JSON.parse(created.body);assert.equal(post.status,'draft');assert.match(String(post.content&&post.content.raw||post.content&&post.content.rendered||''),/Authenticated REST roundtrip/);step('authenticated-create-draft',{postId:post.id,status:created.status});
  const png=Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jwioAAAAASUVORK5CYII=','base64');
  const boundary='----HarmonyWordPress'+Date.now();
  const mediaBody=Buffer.concat([
    Buffer.from('--'+boundary+'\r\nContent-Disposition: form-data; name="file"; filename="auth-rest.png"\r\nContent-Type: image/png\r\n\r\n','utf8'),
    png,
    Buffer.from('\r\n--'+boundary+'--\r\n','utf8')
  ]);
  const mediaReply=await exchange(siteRestUrl(site,'/wp/v2/media'),'POST',{'Content-Type':'multipart/form-data; boundary='+boundary,'Cookie':session.cookie,'X-WP-Nonce':session.nonce,'User-Agent':'WordPressHarmony/23.6'},mediaBody);
  assert.ok(mediaReply.status===200||mediaReply.status===201,mediaReply.body.slice(0,400));const attachment=JSON.parse(mediaReply.body);assert.equal(attachment.mime_type,'image/png');assert.ok(attachment.source_url);step('authenticated-media-upload',{mediaId:attachment.id,sourceUrl:attachment.source_url});
  const deletedMedia=await authenticatedSiteRest({exchange},session,'/wp/v2/media/'+attachment.id+'?force=true',{method:'DELETE'});
  assert.ok(deletedMedia.status===200||deletedMedia.status===410,deletedMedia.body.slice(0,200));step('authenticated-media-delete',{status:deletedMedia.status});
  const deletedPost=await authenticatedSiteRest({exchange},session,'/wp/v2/posts/'+post.id+'?force=true',{method:'DELETE'});
  assert.ok(deletedPost.status===200||deletedPost.status===410,deletedPost.body.slice(0,200));step('authenticated-draft-delete',{status:deletedPost.status});
  report.passed=true;
 }catch(error){report.error=String(error&&error.stack||error).replaceAll(password,'[redacted]');process.exitCode=1;}
 finally{
  fs.writeFileSync(path.join(out,'SiteRest.ts'),fs.readFileSync(path.join(sourceDir,'SiteRest.ts')));
  fs.copyFileSync(__filename,path.join(out,'test-source.cjs'));
  fs.writeFileSync(path.join(out,'report.json'),JSON.stringify(report,null,2));
  console.log(JSON.stringify({passed:report.passed,steps:report.steps.map(s=>s.name),error:report.error},null,2));
 }
})();
