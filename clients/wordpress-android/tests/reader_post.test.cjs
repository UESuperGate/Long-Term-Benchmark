'use strict';
const test=require('node:test'),assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path');
const ts=require(process.env.LTB_TYPESCRIPT||'C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');
const filename=path.resolve(__dirname,'../harmony/entry/src/main/ets/core/ReaderPost.ts'),exportsObject={};
new Function('exports',ts.transpileModule(fs.readFileSync(filename,'utf8'),{compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2020}}).outputText)(exportsObject);
const {readerPostPath,readerPostUpdatePath,readerCanLikePost,decodeReaderPost,ReaderPostRepository}=exportsObject;
const address={siteId:'1234',postId:'91'};
const payload={ID:91,site_ID:1234,title:'A &amp;amp; <b>story</b>',content:'<p>Full body</p><iframe src="https://video.example/embed/91"></iframe><img src="https://media.example/full.jpg"><script>embedSupport()</script>',URL:'https://site.example/post',site_URL:'https://old.example',site_name:'Old',like_count:3,comment_count:999,comments_open:false,discussion:{comment_count:2,comments_open:true},i_like:true,is_following:true,site_is_private:false,is_jetpack:false,use_excerpt:true,excerpt:'<p>Excerpt</p>',meta:{data:{site:{ID:1234,name:'Real site',URL:'https://site.example',is_private:true,jetpack:true},likes:{found:3}}},attachments:{picture:{URL:'https://media.example/full.jpg'}},railcar:{token:'not-a-credential'}};
function reply(value=payload,status=200){return{status,body:JSON.stringify(value)};}

test('RSS cold read uses source v1.3 while cached refresh preserves source sites/v1.2 path and feed identity',()=>{
 const feed={siteId:'0',postId:'91',feedId:'71',feedItemId:'92'};
 assert.equal(readerPostPath(feed),'/rest/v1.3/read/feed/71/posts/92/?meta=site,likes');
 assert.equal(readerPostUpdatePath(feed),'/rest/v1.2/read/sites/0/posts/91/?meta=site,likes');
 const dto={...payload,site_ID:0,meta:undefined,feed_ID:71,feed_item_ID:92,is_external:true};
 const post=decodeReaderPost(feed,reply(dto));assert.deepEqual(post.address,feed);assert.equal(post.feedId,'71');assert.equal(post.feedItemId,'92');
 assert.equal(readerCanLikePost(post),false);assert.equal(readerCanLikePost({...post,jetpack:true}),true);assert.equal(readerCanLikePost({...post,jetpack:true,discover:true}),false);
 assert.throws(()=>decodeReaderPost(feed,reply({...dto,feed_ID:72})),/feed changed/);
 assert.throws(()=>readerPostPath({...feed,feedItemId:'92?other'}));
});
test('Reader uses exact original v1.1 endpoint; invalid IDs cannot change route/query',()=>{
 assert.equal(readerPostPath(address),'/rest/v1.1/read/sites/1234/posts/91/?meta=site,likes');
 for(const value of ['0','-1','91/?meta=other','1e3','9007199254740992'])assert.throws(()=>readerPostPath({...address,postId:value}));
});
test('Reader preserves complete HTML/raw title and metadata while applying source discussion/site precedence',()=>{
 const result=decodeReaderPost(address,reply());
 assert.equal(result.content,payload.content);assert.equal(result.rawTitle,payload.title);
 assert.equal(result.comments,2);assert.equal(result.commentsOpen,true);assert.equal(result.siteUrl,'https://site.example');
 assert.equal(result.siteName,'Real site');assert.equal(result.privateSite,true);assert.equal(result.jetpack,true);
 assert.equal(result.useExcerpt,true);assert.equal(result.excerpt,payload.excerpt);
 assert.deepEqual(JSON.parse(result.rawResponse),payload);assert.equal(result.likes,3);assert.equal(result.liked,true);
 // The raw title is intentionally not passed through Stats' always-Jsoup mapper.
 assert.equal(decodeReaderPost(address,reply({...payload,title:'&amp;amp;'})).rawTitle,'&amp;amp;');
});
test('Reader rejects service failures and mismatched post/site, with no browser URL fallback',()=>{
 assert.throws(()=>decodeReaderPost(address,reply(payload,403)));
 assert.throws(()=>decodeReaderPost(address,reply({...payload,ID:92})));
 assert.throws(()=>decodeReaderPost(address,reply({...payload,meta:{data:{site:{ID:5678}}}})));
 const value=decodeReaderPost(address,reply({...payload,discussion:undefined,meta:undefined}));
 assert.equal(value.comments,999);assert.equal(value.commentsOpen,false);assert.equal(value.siteUrl,'https://old.example');
});
test('Back/new navigation and account switch invalidate deferred Reader responses',async()=>{
 let resolve,account='id:5',paths=[];
 const repository=new ReaderPostRepository({get:async value=>{paths.push(value);return new Promise(done=>resolve=done);},checkContext(value){if(value!==account)throw Error('account changed');}});
 const first=repository.fetch('id:5',address);await Promise.resolve();repository.cancel();resolve(reply());
 await assert.rejects(first,/navigation changed/);assert.equal(paths.length,1);
 const second=repository.fetch('id:5',address);await Promise.resolve();account='id:6';resolve(reply());
 await assert.rejects(second,/account changed/);assert.equal(paths.length,2);
});

function memoryStorage(){const values=new Map();return{values,read:async(kind,account,address)=>values.get(kind+'|'+account+'|'+address.siteId+'|'+address.postId)||'',write:async(kind,account,address,value)=>{values.set(kind+'|'+account+'|'+address.siteId+'|'+address.postId,value);},clear:async()=>values.clear()};}
test('durable source cache displays without HTTP and refreshes via v1.2 while retaining local metadata',async()=>{
 const storage=memoryStorage(),paths=[];let server=payload;
 const transport={get:async path=>{paths.push(path);return reply(server);},checkContext(){}};
 const first=new ReaderPostRepository(transport,storage);await first.fetch('id:5',address);
 const second=new ReaderPostRepository(transport,storage),cached=await second.cached('id:5',address);
 assert.equal(paths.length,1);assert.equal(cached.content,payload.content);
 server={...payload,title:'Updated',content:'<p>New complete body</p>',like_count:4,URL:'https://missing.example/new',meta:{data:{site:{ID:1234,name:'Changed site',URL:'https://other.example',is_private:false,jetpack:false}}}};
 const refreshed=await second.fetch('id:5',address);
 assert.equal(paths[1],'/rest/v1.2/read/sites/1234/posts/91/?meta=site,likes');
 assert.equal(refreshed.content,server.content);assert.equal(refreshed.likes,4);
 assert.equal(refreshed.url,payload.URL);assert.equal(refreshed.siteName,'Real site');assert.equal(refreshed.privateSite,true);
 assert.deepEqual(JSON.parse(refreshed.rawResponse),payload);assert.deepEqual(JSON.parse(refreshed.updateRawResponse),server);
});
test('failed refresh retains complete source cache and logout drains pending cache writes before clearing',async()=>{
 const storage=memoryStorage();let fail=false;
 const transport={get:async()=>reply(payload,fail?503:200),checkContext(){}};
 const repository=new ReaderPostRepository(transport,storage);await repository.fetch('id:5',address);fail=true;
 await assert.rejects(repository.fetch('id:5',address));assert.equal((await repository.cached('id:5',address)).content,payload.content);
 await repository.clearCache();assert.equal(storage.values.size,0);assert.equal(await repository.cached('id:5',address),null);
});
