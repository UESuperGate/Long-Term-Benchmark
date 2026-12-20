"use strict";
const test=require('node:test'),assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path');
const ts=require('C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript'),cache=new Map();
const base=path.resolve(__dirname,'../harmony/entry/src/main/ets/core');
function load(name){if(cache.has(name))return cache.get(name);const out={};cache.set(name,out);new Function('exports','require',ts.transpileModule(fs.readFileSync(path.join(base,name+'.ts'),'utf8'),{compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2020}}).outputText)(out,name=>load(name.replace('./','')));return out;}
const {ReaderCommentsRepository,readerCommentsPath,stripReaderCommentScripts}=load('ReaderComments');
const address={siteId:'701',postId:'91'},row={ID:1,post:{ID:91},parent:{ID:0},status:'approved',content:'<p>Comment</p><script>remove()</script>',date:'2026-12-16T00:00:00Z',author:{name:'Ann &amp; Bob'},meta:{data:{likes:{found:2,i_like:false}}}};
function storage(){const map=new Map();return{map,read:async(kind,account,address)=>map.get(kind+'|'+account+'|'+address.postId)||'',write:async(kind,account,address,value)=>{map.set(kind+'|'+account+'|'+address.postId,value);},clear:async()=>map.clear()};}
const reply=(body,status=200)=>({status,body:JSON.stringify(body)});
test('source comments query and literal script removal retain case/unterminated behavior',()=>{
 assert.equal(readerCommentsPath(address,2),'/rest/v1.1/sites/701/posts/91/replies/?number=20&meta=likes&force=wpcom&hierarchical=true&order=ASC&page=2');
 assert.match(readerCommentsPath(address,1,true),/number=1&/);
 assert.equal(stripReaderCommentScripts('a<script>x</script>b<script>y</script>c'),'abc');
 assert.equal(stripReaderCommentScripts('a<script>unfinished'),'a<script>unfinished');
 assert.equal(stripReaderCommentScripts('<SCRIPT>upper</SCRIPT>'),'<SCRIPT>upper</SCRIPT>');
});
test('real repository merges source pages and retains complete cold comment cache',async()=>{
 const store=storage(),calls=[];let rows=[row];
 const transport={checkContext(){},get:async path=>{calls.push(path);return reply({comments:rows});},request:async()=>reply({success:true})};
 const model=new ReaderCommentsRepository(transport,store);await model.select('id:5',address);await model.fetch();
 assert.equal(model.snapshot()[0].content,'<p>Comment</p>');assert.deepEqual(JSON.parse(model.snapshot()[0].rawResponse),row);
 rows=[];await model.next();assert.equal(model.snapshot().length,1);assert.equal(model.canLoadMore(),false);
 const cold=new ReaderCommentsRepository(transport,store);await cold.select('id:5',address);assert.equal(cold.snapshot().length,1);assert.equal(calls.length,2);
});
test('failed comment write removes the source optimistic row; explicit retry uses parent endpoint once',async()=>{
 const calls=[],store=storage();let fail=true,added=0;
 const model=new ReaderCommentsRepository({checkContext(){},get:async()=>reply({comments:[row]}),request:async(path,method,body)=>{calls.push({path,method,body});return fail?reply({},503):reply({...row,ID:2,parent:{ID:1},content:'New'});}},store,async()=>{added++;});
 await model.select('id:5',address);await model.fetch();const pending=model.submit('New','1','Current user');assert.equal(model.snapshot().filter(row=>row.pending).length,1);
 await assert.rejects(pending);assert.equal(model.snapshot().length,1);assert.equal(calls.length,1);assert.equal(added,0);
 fail=false;await model.submit('New','1');assert.equal(calls.length,2);assert.equal(calls[1].path,'/rest/v1.1/sites/701/comments/1/replies/new');assert.deepEqual(JSON.parse(calls[1].body),{content:'New'});assert.equal(added,1);assert.equal(model.snapshot().some(row=>row.pending),false);
});
test('comment likes roll back both visible state and durable cache on failure without auto replay',async()=>{
 const store=storage(),calls=[];let fail=true;
 const model=new ReaderCommentsRepository({checkContext(){},get:async()=>reply({comments:[row]}),request:async path=>{calls.push(path);return fail?reply({success:false}):reply({success:true});}},store);
 await model.select('id:5',address);await model.fetch();const pending=model.like('1',true);assert.equal(model.snapshot()[0].likes,3);
 await assert.rejects(pending);assert.equal(model.snapshot()[0].liked,false);assert.equal(model.snapshot()[0].likes,2);assert.equal(calls.length,1);
 const cold=new ReaderCommentsRepository({checkContext(){},get:async()=>reply({comments:[]}),request:async()=>reply({})},store);await cold.select('id:5',address);assert.equal(cold.snapshot()[0].liked,false);
 fail=false;assert.equal(await model.like('1',true),true);assert.equal(await model.like('1',true),false);assert.equal(calls.length,2);
});
