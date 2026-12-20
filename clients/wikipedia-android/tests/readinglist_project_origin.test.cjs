'use strict';
// Configuration/protocol tests of actual core classes, never native case scores.
const test=require('node:test'),assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path');
const ts=require('C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');
const directory=path.join(__dirname,'../harmony/entry/src/main/ets/core'),cache=new Map();
function core(name){if(cache.has(name))return cache.get(name);const exports={};
 new Function('exports','require',ts.transpileModule(fs.readFileSync(path.join(directory,name+'.ts'),'utf8'),{compilerOptions:{target:ts.ScriptTarget.ES2020,module:ts.ModuleKind.CommonJS}}).outputText)(exports,value=>core(value.replace('./','')));cache.set(name,exports);return exports;}
const config=core('ReadingListProjectOriginConfig'),{ReadingListApi,remoteArticle}=core('ReadingListApi');
const project=()=>({...config.READING_LIST_PROJECT_ORIGIN_OVERRIDES});
async function configured(value,run){const before=config.READING_LIST_PROJECT_ORIGIN_OVERRIDES;try{config.READING_LIST_PROJECT_ORIGIN_OVERRIDES=value;await run();}finally{config.READING_LIST_PROJECT_ORIGIN_OVERRIDES=before;}}
const page=language=>({language,title:'Paris',pageId:1,description:'',thumbnail:'',revision:0});
function server(){const entries=[],requests=[];return {entries,requests,async request(url,method,body){requests.push({url,method,body});
 if(method==='POST'){const incoming=JSON.parse(body),batch=incoming.batch||[incoming],ids=batch.map((value,index)=>{const id=entries.length+1;entries.push({...value,id,listId:1});return {id};});return {status:200,body:JSON.stringify(incoming.batch?{batch:ids}:ids[0])};}
 return {status:200,body:JSON.stringify({entries})};}};}

test('empty production configuration keeps public HTTPS and rejects all local projects',async()=>{
 assert.deepEqual(project(),{});assert.equal(config.readingListProjectOrigin('en'),'https://en.wikipedia.org');
 assert.equal(config.readingListProjectOrigin('fr'),'https://fr.wikipedia.org');assert.equal(config.readingListProjectOrigin('nb'),'https://no.wikipedia.org');
 assert.equal(remoteArticle({project:'https://en.wikipedia.org/',title:'Paris'}).language,'en');
 for(const url of ['http://localhost','http://localhost:81','http://127.0.0.1:81','http://en.wikipedia.org'])assert.throws(()=>remoteArticle({project:url,title:'Paris'}),/Unsupported/);
 const transport=server();await new ReadingListApi(transport,'en').add('public-fixture',1,[page('en'),page('fr')]);
 assert.deepEqual(transport.entries.map(x=>x.project),['https://en.wikipedia.org','https://fr.wikipedia.org']);
});

test('explicit frozen WikiSite identities roundtrip unchanged through one role-independent service',async()=>configured({en:'http://localhost',fr:'http://localhost:81'},async()=>{
 const transport=server(),api=new ReadingListApi(transport,'en','http://127.0.0.1:52216');
 await api.add('public-fixture',1,[page('en'),page('fr')]);const read=await api.entries(1);
 assert.deepEqual(read.map(x=>x.project),['http://localhost','http://localhost:81']);
 assert.deepEqual(read.map(x=>{const p=remoteArticle(x);return p.language+':'+p.title;}),['en:Paris','fr:Paris']);
 assert.ok(transport.requests.every(x=>x.url.startsWith('http://127.0.0.1:52216/api/rest_v1/data/lists/')));
 assert.equal(JSON.parse(transport.requests[0].body).batch[1].project,'http://localhost:81');
}));

test('a configured local project is not merged with the same-language public wiki',async()=>configured({en:'http://localhost',fr:'http://localhost:81'},async()=>{
 for(const url of ['https://en.wikipedia.org','https://fr.wikipedia.org/','http://localhost/','http://localhost:80','http://localhost:81/fr'])assert.throws(()=>remoteArticle({project:url,title:'Paris'}),/Unsupported/);
 assert.equal(remoteArticle({project:'https://de.wikipedia.org',title:'Paris'}).language,'de');
 assert.equal(config.readingListProjectOrigin('de'),'https://de.wikipedia.org');
}));

test('configuration rejects other ports, hosts, schemes, paths and language remapping before upload',async()=>{
 for(const value of [{en:'http://localhost:81'},{fr:'http://localhost'},{en:'https://localhost'},
  {en:'http://localhost:80'},{fr:'http://localhost:82'},{fr:'http://127.0.0.1:81'},
  {fr:'http://localhost:81/'},{fr:'http://localhost:81/x'},{de:'http://localhost:81'},
  {en:'https://outside.example'}])await configured(value,async()=>{
   const transport=server();await assert.rejects(new ReadingListApi(transport,'en').add('public-fixture',1,[page('en')]),/frozen localhost WikiSite/);assert.equal(transport.requests.length,0);
   assert.throws(()=>remoteArticle({project:'https://en.wikipedia.org',title:'Paris'}),/frozen localhost WikiSite/);
  });
});

test('new API instances keep the same explicit language-title identities',async()=>configured({en:'http://localhost',fr:'http://localhost:81'},async()=>{
 const transport=server();await new ReadingListApi(transport,'fr','http://localhost:52216').add('public-fixture',1,[page('fr')]);
 const entry=(await new ReadingListApi(transport,'en','http://localhost:52216').entries(1))[0];
 assert.deepEqual(remoteArticle(entry),{language:'fr',title:'Paris',pageId:0,description:'',thumbnail:'',revision:0});
 assert.equal(entry.project,'http://localhost:81');
}));
