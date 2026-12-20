'use strict';
// Executes the production protocol against the private, unmodified WordPress service.
const fs=require('node:fs'),path=require('node:path'),assert=require('node:assert/strict'),crypto=require('node:crypto');
const ts=require('C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');
const root=path.resolve(__dirname,'../../..'),source=path.resolve(__dirname,'../harmony/entry/src/main/ets/core'),cache=new Map();
function load(name){if(cache.has(name))return cache.get(name);const exports={};cache.set(name,exports);new Function('exports','require',ts.transpileModule(fs.readFileSync(path.join(source,name+'.ts'),'utf8'),{compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2020}}).outputText)(exports,d=>load(d.replace('./','')));return exports;}
const {WordPress}=load('WordPress'),{RpcFault}=load('XmlRpc');
const {postModel,postContent}=load('Content');
const output=path.resolve(process.argv[2]||'');assert.ok(process.argv[2],'Supply a new evidence directory');fs.mkdirSync(output,{recursive:false});
const endpoint='http://127.0.0.1:18767/blog/xmlrpc.php',password=fs.readFileSync(path.join(root,'_sources/integration-services/private/wordpress-admin-password.txt'),'utf8').trim();
const report={passed:false,agentResult:false,nativeClientRegression:false,kind:'production-protocol-real-vendor-service',endpoint,steps:[],sources:{}};
for(const name of ['XmlRpc.ts','WordPress.ts','Discovery.ts','Content.ts']){const data=fs.readFileSync(path.join(source,name));report.sources[name]=crypto.createHash('sha256').update(data).digest('hex');fs.writeFileSync(path.join(output,name),data);}
fs.copyFileSync(__filename,path.join(output,'test-source.cjs'));
const transport={request:async(url,body)=>{assert.equal(url,endpoint);const response=await fetch(url,{method:'POST',headers:{'Content-Type':'text/xml; charset=UTF-8'},body,redirect:'error',signal:AbortSignal.timeout(30000)});return {status:response.status,body:await response.text()};}};
const api=new WordPress(transport,{endpoint,username:'MigrationAdmin',password});let site,post,comment,reply,page,media;
function step(name,detail={}){report.steps.push({name,passed:true,...detail});console.log('PASS '+name);}
(async()=>{try{
 const discovered=await load('Discovery').discoverSite({...transport,get:async url=>{assert.ok(url.startsWith('http://127.0.0.1:18767/blog'));const response=await fetch(url,{redirect:'manual',signal:AbortSignal.timeout(30000)});return {status:response.status,body:await response.text(),location:response.headers.get('location')||''};}},'http://127.0.0.1:18767/blog/wp-admin/');assert.equal(discovered.endpoint,endpoint);step('real-system-list-methods-discovery');
 await assert.rejects(new WordPress(transport,{endpoint,username:'MigrationAdmin',password:'incorrect-private-password'}).sites(),error=>error instanceof RpcFault&&error.code===403);step('invalid-credentials-rejected');
 const sites=await api.sites();assert.equal(sites.length,1);assert.ok(sites[0].administrator);site=sites[0].id;step('authenticated-sites');
 const profile=await api.profile(site);assert.equal(profile.username,'MigrationAdmin');assert.ok(Object.keys(await api.options(site)).length);const taxonomy=await api.taxonomies(site);assert.ok(taxonomy.some(x=>x.name==='category'));assert.ok(Array.isArray(await api.terms(site,'category')));step('profile-options-taxonomies');
 const title='Production protocol '+Date.now(),content='<!-- wp:paragraph --><p>Unicode 中文 😀 &amp; preserved HTML.</p><!-- /wp:paragraph -->';
 post=await api.createPost(site,{post_type:'post',post_status:'draft',post_title:title,post_content:content});let stored=await api.post(site,post);assert.equal(stored.post_status,'draft');assert.equal(stored.post_content,content);assert.ok((await api.posts(site,'post',0,'draft')).some(x=>String(x.post_id)===post));step('draft-and-block-markup-roundtrip',{postId:post});
 await api.editPost(site,post,{post_status:'publish',comment_status:'open',post_title:title+' published'});stored=await api.post(site,post);assert.equal(stored.post_status,'publish');assert.equal(stored.post_title,title+' published');step('private-site-publish');
 comment=await api.createComment(site,post,{content:'Private moderation roundtrip.',author:'MigrationAdmin',author_email:'admin@example.invalid'});await api.editComment(site,comment,{status:'hold',content:'Edited private comment.'});const comments=await api.comments(site,0,'hold');assert.ok(comments.some(x=>String(x.comment_id)===comment&&x.content==='Edited private comment.'));step('comment-create-edit-moderate');
 const detail=await api.comment(site,comment);assert.equal(detail.content,'Edited private comment.');reply=await api.createComment(site,post,{content:'Private threaded reply.',comment_parent:comment});assert.equal(String((await api.comment(site,reply)).parent),comment);await api.editComment(site,comment,{status:'spam'});assert.ok((await api.comments(site,0,'spam')).some(x=>String(x.comment_id)===comment));await api.editComment(site,comment,{status:'approve'});await api.deleteComment(site,comment);assert.equal((await api.comment(site,comment)).status,'trash');await api.editComment(site,comment,{status:'approve'});assert.equal((await api.comment(site,comment)).status,'approve');assert.ok((await api.comments(site,0,'approve')).some(x=>String(x.comment_id)===comment));step('threaded-reply-filter-trash-restore');
 page=await api.createPost(site,{post_type:'page',post_status:'draft',post_title:title+' page',post_content:'<p>Private page</p>'});assert.ok((await api.posts(site,'page')).some(x=>String(x.post_id)===page));step('pages');
 const pageDraft=postModel(await api.post(site,page));
 pageDraft.scheduledAt=Math.ceil((Date.now()+15*60_000)/1000)*1000;
 await api.editPost(site,page,postContent(pageDraft,'future'));
 assert.ok((await api.posts(site,'page',0,'future',pageDraft.title)).some(x=>String(x.post_id)===page));
 const scheduledPage=postModel(await api.post(site,page));
 assert.equal(scheduledPage.status,'future');
 assert.equal(scheduledPage.scheduledAt,pageDraft.scheduledAt);
 await api.editPost(site,page,postContent(scheduledPage,'publish'));
 assert.equal(postModel(await api.post(site,page)).status,'publish');
 assert.ok(!(await api.posts(site,'page',0,'future',pageDraft.title)).some(x=>String(x.post_id)===page));
 step('schedule-page-and-publish-now');
 const image=await api.upload(site,'migration-'+Date.now()+'.png','image/png','iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+aFZkAAAAASUVORK5CYII=');media=String(image.id);assert.ok(media&&media!=='undefined');assert.ok((await api.media(site)).some(x=>String(x.attachment_id)===media));step('binary-upload-and-media-library',{attachmentId:media});
 const {mediaModel,mediaUpdate}=load('Content');let imageMetadata=mediaModel(await api.mediaItem(site,media));assert.equal(imageMetadata.mime,'image/png');assert.equal(imageMetadata.width,1);assert.equal(imageMetadata.height,1);
 imageMetadata.title='Updated image '+Date.now();imageMetadata.caption='Native caption 中文';imageMetadata.description='Attachment description';await api.editPost(site,media,mediaUpdate(imageMetadata));const updated=mediaModel(await api.mediaItem(site,media));assert.equal(updated.title,imageMetadata.title);assert.equal(updated.caption,imageMetadata.caption);assert.equal(updated.description,imageMetadata.description);assert.ok((await api.media(site,0,'image')).some(x=>String(x.attachment_id)===media));assert.ok(!(await api.media(site,0,'audio')).some(x=>String(x.attachment_id)===media));step('media-detail-metadata-edit-and-type-filter');
 report.passed=true;
}catch(error){report.error=String(error.stack||error).split(password).join('[redacted]');process.exitCode=1;}finally{
 try{if(reply)await api.deleteComment(site,reply);if(comment)await api.deleteComment(site,comment);for(const id of [post,page,media].filter(Boolean))await api.deletePost(site,id);step('cleanup-private-fixtures');}catch(error){report.cleanupError=String(error).split(password).join('[redacted]');report.passed=false;process.exitCode=1;}
 fs.writeFileSync(path.join(output,'report.json'),JSON.stringify(report,null,2));if(report.error)console.error(report.error);
}})();
