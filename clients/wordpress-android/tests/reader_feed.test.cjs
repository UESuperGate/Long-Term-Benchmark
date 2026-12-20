'use strict';
const test=require('node:test'),assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path');
const ts=require(process.env.LTB_TYPESCRIPT||'C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');
const api={};new Function('exports',ts.transpileModule(fs.readFileSync(path.resolve(__dirname,'../harmony/entry/src/main/ets/core/ReaderFeed.ts'),'utf8'),{compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2020}}).outputText)(api);
const tag={slug:'following',type:0,endpoint:'https://public-api.wordpress.com/rest/v1/read/following'};
function row(id,extra={}){return{blogId:'7',postId:String(id),feedId:'0',feedItemId:'0',title:'Post '+id,excerpt:'Excerpt',content:'<p>Full</p>',likes:1,comments:2,following:true,liked:false,commentsOpen:true,useExcerpt:false,published:'2026-12-'+String(id).padStart(2,'0')+'T00:00:00Z',dateLiked:'',dateTagged:'',score:0,rawResponse:JSON.stringify({ID:id}),...extra};}
test('saved timestamp keeps original UTC second precision instead of introducing fractional sort keys',()=>{
 assert.equal(api.readerSavedTimestamp(0),'1970-01-01T00:00:00Z');
 assert.equal(api.readerSavedTimestamp(Date.parse('2026-12-17T08:09:10.987Z')),'2026-12-17T08:09:10Z');
 assert.equal(api.readerSavedTimestamp(-1),'1969-12-31T23:59:59Z');
});
test('stored endpoint precedence and the source default-tag prohibition are retained',()=>{
 let called=0;const sanitize=s=>{called++;return 'source-sanitized';};
 assert.equal(api.readerTagEndpoint(tag,'ignored',sanitize),'read/following');
 assert.equal(api.readerTagEndpoint({...tag,endpoint:''},'https://api.example/rest/v1/read/liked',sanitize),'read/liked');
 assert.equal(api.readerTagEndpoint({...tag,endpoint:''},'',sanitize),null);assert.equal(called,0);
 assert.equal(api.readerTagEndpoint({slug:'topic',type:1,endpoint:''},'',sanitize),'read/tags/source-sanitized/posts');assert.equal(called,1);
 assert.equal(api.readerRelativeEndpoint('https://api.example/rest/v1/other'),'other');
 assert.equal(api.readerRelativeEndpoint('HTTP://api.example/read/topic'),'HTTP://api.example/read/topic');
});
test('tag/blog/RSS request shapes preserve the original version, ordering, and query encoding',()=>{
 const before='2026-12-17T01:02:03+00:00';
 assert.equal(api.readerFeedPath({kind:'tag',tag},'newer','read/following',before),'/rest/v1.2/read/following?number=20&order=DESC&meta=site,likes');
 assert.equal(api.readerFeedPath({kind:'tag',tag},'gap','read/following',before),'/rest/v1.2/read/following?number=20&order=DESC&before=2026-12-17T01%3A02%3A03%2B00%3A00&meta=site,likes');
 assert.equal(api.readerFeedPath({kind:'blog',id:'7'},'older','',before),'/rest/v1.2/read/sites/7/posts/?meta=site,likes&before=2026-12-17T01%3A02%3A03%2B00%3A00');
 assert.equal(api.readerFeedPath({kind:'feed',id:'91'},'gap','',before),'/rest/v1.2/read/feed/91/posts/?meta=site,likes');
 assert.throws(()=>api.readerFeedPath({kind:'tag',tag},'newer',''));
 assert.throws(()=>api.readerFeedPath({kind:'feed',id:'1/?foo'},'newer',''));
});
test('source comparison ignores raw metadata/date changes, but checks full content and feed IDs globally',()=>{
 const old=row(1,{content:''});assert.equal(api.compareReaderFeedPosts([],[]),'unchanged');
 assert.equal(api.compareReaderFeedPosts([{...old,rawResponse:'different attachments',published:'new date'}],[old]),'unchanged');
 assert.equal(api.compareReaderFeedPosts([row(1)],[row(1)]),'changed'); // real excludeText=true DB projection
 for(const field of ['title','excerpt','content','feedId','feedItemId'])assert.equal(api.compareReaderFeedPosts([{...old,[field]:'changed'}],[old]),'changed',field);
 assert.equal(api.compareReaderFeedPosts([{...old,likes:9},row(2)],[old]),'new');
});
test('empty or equivalent refresh keeps cached associations; unchanged gap fill only removes marker',()=>{
 const old=row(1,{content:''}),snapshot={rows:[old],gapKey:'7|1'};
 assert.deepEqual(api.mergeReaderFeed(snapshot,[],[old],'refresh',tag).snapshot,snapshot);
 assert.deepEqual(api.mergeReaderFeed(snapshot,[{...old,rawResponse:'new metadata'}],[old],'refresh',tag).snapshot,snapshot);
 assert.deepEqual(api.mergeReaderFeed(snapshot,[],[old],'gap',tag).snapshot,{rows:[old],gapKey:''});
 assert.equal(snapshot.gapKey,'7|1');
});
test('no-overlap newer creates second-last gap and drops only last incoming row',()=>{
 const snapshot={rows:[row(1)],gapKey:''},server=[row(5),row(4),row(3)];
 const result=api.mergeReaderFeed(snapshot,server,snapshot.rows,'newer',tag);
 assert.equal(result.result,'new');assert.deepEqual(result.snapshot.rows.map(x=>x.postId),['5','4','1']);assert.equal(result.snapshot.gapKey,'7|4');
 assert.equal(server.length,3);assert.equal(snapshot.rows.length,1);
});
test('overlap suppresses new gap; replacing an old gap deletes strictly older associations',()=>{
 const snapshot={rows:[row(3),row(2),row(1)],gapKey:'7|2'};
 const overlap=api.mergeReaderFeed(snapshot,[row(4),row(3)],snapshot.rows,'newer',tag);
 assert.equal(overlap.snapshot.gapKey,'7|2');assert.equal(overlap.snapshot.rows.length,4);
 const replacement=api.mergeReaderFeed(snapshot,[row(7),row(6),row(5)],snapshot.rows,'newer',tag);
 assert.deepEqual(replacement.snapshot.rows.map(x=>x.postId),['7','6','3','2']);assert.equal(replacement.snapshot.gapKey,'7|6');
 const fill=api.mergeReaderFeed(snapshot,[row(2,{likes:9}),row(1,{likes:9})],snapshot.rows,'gap',tag);
 assert.deepEqual(fill.snapshot.rows.map(x=>x.postId),['3','2','1']);assert.equal(fill.snapshot.gapKey,'');
});
test('changed tag refresh replaces associations while blog refresh retains other cached posts',()=>{
 const old=[row(2),row(1)],server=[row(2,{likes:5})];
 assert.deepEqual(api.mergeReaderFeed({rows:old,gapKey:''},server,old,'refresh',tag).snapshot.rows.map(x=>x.postId),['2']);
 assert.deepEqual(api.mergeReaderFeed({rows:old,gapKey:''},server,old,'refresh').snapshot.rows.map(x=>x.postId),['2','1']);
});
test('liked, following, search, topic, bookmarked sorts and before cursor use distinct source fields',()=>{
 const rows=[row(1,{dateLiked:'Z',dateTagged:'Z',score:9}),row(2,{dateLiked:'A',dateTagged:'A',score:1})];
 const cases=[[{...tag,endpoint:'https://api/read/liked'},'1'],[tag,'2'],[{...tag,type:4},'1'],[{...tag,type:1,endpoint:'https://api/read/tags/test/posts'},'1'],[{...tag,type:5},'1']];
 for(const [stream,first]of cases)assert.equal(api.sortReaderFeedRows(rows,stream)[0].postId,first);
 assert.equal(api.readerFeedBefore({rows,gapKey:'7|1'},'gap',tag),rows[0].published);
 assert.equal(api.readerFeedBefore({rows,gapKey:''},'older',tag),rows[0].published);
});
test('23.7 requested and updated state remain distinct and forced-following refresh stays 23.6-only',()=>{
 const base=new api.ReaderFeedLoadState('23.6'),final=new api.ReaderFeedLoadState('23.7');
 base.start();final.start();assert.equal(base.acceptsDataLoaded(),true);assert.equal(final.requested,true);assert.equal(final.acceptsDataLoaded(),false);
 final.finish();assert.equal(final.acceptsDataLoaded(),true);assert.equal(final.updating,false);
 assert.equal(base.forceRefresh('FOLLOWED_BLOGS'),true);assert.equal(final.forceRefresh('FOLLOWED_BLOGS'),false);assert.equal(final.forceRefresh('TAGS'),true);
});
