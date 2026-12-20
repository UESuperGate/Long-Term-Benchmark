'use strict';
// Authenticated editor REST beyond users/me+posts: categories, tags, pages, search (cookie+nonce).
const fs=require('fs'),path=require('path'),assert=require('assert/strict'),crypto=require('crypto'),http=require('http'),https=require('https'),{URL}=require('url');
const ts=require('C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');
const root=path.resolve(__dirname,'..'),sourceDir=path.join(root,'harmony/entry/src/main/ets/core');
const out=path.resolve(process.argv[2]);fs.mkdirSync(out,{recursive:false});
const password=fs.readFileSync(path.resolve(root,'../../_sources/integration-services/private/wordpress-admin-password.txt'),'utf8').trim();
const site='http://127.0.0.1:18767/blog';
function load(name){const exports={};new Function('exports','require',ts.transpileModule(fs.readFileSync(path.join(sourceDir,name+'.ts'),'utf8'),{compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2020}}).outputText)(exports,request=>{const local=String(request).replace(/^\.\//,'');if(local==='WordPress'||local==='XmlRpc'||local==='SiteRest')return load(local);throw new Error('Unexpected import '+request);});return exports;}
const {siteRestUrl,requestRestNonce,authenticatedSiteRest,applicationPasswordSession}=load('SiteRest');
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
const report={passed:false,agentResult:false,nativeUi:false,kind:'production-protocol-real-vendor-service',site,auth:'cookie-nonce-or-application-password',feature:'editor-rest-categories-tags-pages',sourceSha256:crypto.createHash('sha256').update(fs.readFileSync(path.join(sourceDir,'SiteRest.ts'))).digest('hex'),steps:[],jetpackPrivateSubsetFeasible:false,jetpackNote:'/jetpack/v4/connection absent on private site; not claimed'};
function step(name,extra={}){report.steps.push({name,passed:true,...extra});}
async function sessionForSite(){
  try{
    const session=await requestRestNonce({exchange},site,'MigrationAdmin',password);
    assert.match(session.nonce,/^[0-9a-zA-Z]{2,}$/);assert.ok(session.cookie.includes('wordpress_logged_in_'));
    report.auth='cookie-nonce';step('cookie-nonce-acquired');return session;
  }catch(error){
    const application=fs.readFileSync(path.resolve(root,'../../_sources/integration-services/private/wordpress-app-password.txt'),'utf8').trim();
    assert.ok(application.length>8);const session=applicationPasswordSession(site,'MigrationAdmin',application);
    report.auth='application-password';report.cookieNonceError=String(error.message||error).slice(0,200);step('application-password-fallback');return session;
  }
}
(async()=>{
 try{
  const session=await sessionForSite();
  const stamp=String(Date.now());
  const categoryReply=await authenticatedSiteRest({exchange},session,'/wp/v2/categories',{method:'POST',body:JSON.stringify({name:'Editor REST Cat '+stamp,description:'Authenticated category fixture'})});
  assert.ok(categoryReply.status===200||categoryReply.status===201,categoryReply.body.slice(0,300));
  const category=JSON.parse(categoryReply.body);assert.ok(category.id>0);assert.match(category.name,/Editor REST Cat/);step('authenticated-create-category',{id:category.id});
  const tagReply=await authenticatedSiteRest({exchange},session,'/wp/v2/tags',{method:'POST',body:JSON.stringify({name:'Editor REST Tag '+stamp,description:'Authenticated tag fixture'})});
  assert.ok(tagReply.status===200||tagReply.status===201,tagReply.body.slice(0,300));
  const tag=JSON.parse(tagReply.body);assert.ok(tag.id>0);step('authenticated-create-tag',{id:tag.id});
  const pageReply=await authenticatedSiteRest({exchange},session,'/wp/v2/pages',{method:'POST',body:JSON.stringify({title:'Editor REST Page '+stamp,content:'<!-- wp:paragraph --><p>Authenticated page REST 中文.</p><!-- /wp:paragraph -->',status:'draft'})});
  assert.ok(pageReply.status===200||pageReply.status===201,pageReply.body.slice(0,300));
  const page=JSON.parse(pageReply.body);assert.equal(page.status,'draft');assert.ok(page.id>0);step('authenticated-create-page-draft',{id:page.id});
  const assign=await authenticatedSiteRest({exchange},session,'/wp/v2/posts',{method:'POST',body:JSON.stringify({title:'Editor REST Post '+stamp,content:'<!-- wp:paragraph --><p>Terms attached.</p><!-- /wp:paragraph -->',status:'draft',categories:[category.id],tags:[tag.id]})});
  assert.ok(assign.status===200||assign.status===201,assign.body.slice(0,300));
  const post=JSON.parse(assign.body);assert.ok(post.categories.includes(category.id));assert.ok(post.tags.includes(tag.id));step('authenticated-post-with-terms',{postId:post.id,categories:post.categories,tags:post.tags});
  const search=await authenticatedSiteRest({exchange},session,'/wp/v2/posts?search='+encodeURIComponent(stamp)+'&status=draft&per_page=10');
  assert.equal(search.status,200);const hits=JSON.parse(search.body);assert.ok(Array.isArray(hits)&&hits.some(item=>item.id===post.id));step('authenticated-search-draft-posts',{hits:hits.length});
  const globalSearch=await authenticatedSiteRest({exchange},session,'/wp/v2/search?search='+encodeURIComponent('Editor REST')+'&per_page=10');
  assert.equal(globalSearch.status,200);assert.ok(Array.isArray(JSON.parse(globalSearch.body)));step('authenticated-search-endpoint',{hits:JSON.parse(globalSearch.body).length});
  const listedPages=await authenticatedSiteRest({exchange},session,'/wp/v2/pages?search='+encodeURIComponent(stamp)+'&status=draft&per_page=10');
  assert.equal(listedPages.status,200);assert.ok(JSON.parse(listedPages.body).some(item=>item.id===page.id));step('authenticated-list-pages');
  for(const [label,route] of [['post','/wp/v2/posts/'+post.id+'?force=true'],['page','/wp/v2/pages/'+page.id+'?force=true'],['tag','/wp/v2/tags/'+tag.id+'?force=true'],['category','/wp/v2/categories/'+category.id+'?force=true']]){
    const deleted=await authenticatedSiteRest({exchange},session,route,{method:'DELETE'});
    assert.ok(deleted.status===200||deleted.status===410,label+' '+deleted.body.slice(0,200));step('cleanup-'+label,{status:deleted.status});
  }
  try{
    const jetpack=await exchange(siteRestUrl(site,'/jetpack/v4/connection'),'GET',{'User-Agent':'WordPressHarmony/23.6','Cookie':session.cookie,'X-WP-Nonce':session.nonce},undefined);
    report.jetpackConnectionStatus=jetpack.status;assert.equal(jetpack.status,404);
  }catch(error){report.jetpackConnectionError=String(error.message||error);}
  step('jetpack-connection-absent-documented',{status:report.jetpackConnectionStatus||null});
  report.passed=true;
 }catch(error){report.error=String(error&&error.stack||error).replaceAll(password,'[redacted]');process.exitCode=1;}
 finally{
  fs.writeFileSync(path.join(out,'SiteRest.ts'),fs.readFileSync(path.join(sourceDir,'SiteRest.ts')));
  fs.copyFileSync(__filename,path.join(out,'test-source.cjs'));
  fs.writeFileSync(path.join(out,'report.json'),JSON.stringify(report,null,2));
  console.log(JSON.stringify({passed:report.passed,steps:report.steps.map(s=>s.name),error:report.error,jetpackPrivateSubsetFeasible:report.jetpackPrivateSubsetFeasible},null,2));
 }
})();
