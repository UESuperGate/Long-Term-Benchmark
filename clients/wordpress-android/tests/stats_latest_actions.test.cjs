'use strict';
const test=require('node:test'),assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path');
const ts=require(process.env.LTB_TYPESCRIPT||'C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');
const root=path.resolve(__dirname,'../harmony/entry/src/main/ets');
const captured=[];let failure=false;
const shareKit={systemShare:{SharedData:class{constructor(record){this.record=record;}},ShareController:class{
 constructor(data){this.data=data;}
 async show(context,options){captured.push({record:this.data.record,context,options});if(failure)throw new Error('native-specific failure');}
}}};
function load(filename){const exports={};new Function('exports','require',ts.transpileModule(fs.readFileSync(filename,'utf8'),{compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2020}}).outputText)(exports,name=>{
 if(name==='@kit.ShareKit')return shareKit;
 const base=path.resolve(path.dirname(filename),name);return load(fs.existsSync(base+'.ts')?base+'.ts':base+'.ets');
});return exports;}
const {statsLatestPostChart,hasStatsLatestPostData,statsLatestPostShare}=load(path.join(root,'core/StatsLatestPost.ts'));
const {shareStatsPost}=load(path.join(root,'platform/StatsSharing.ets'));
const model={id:'91',title:'  A &amp; <b>story</b>  ',url:'https://paid.example/a?x=A%26B#fragment',publishedAt:0,featuredImage:'',views:0,likes:0,comments:0,dayViews:[]};

test('original engagement predicate accepts each independent positive source count',()=>{
 assert.equal(hasStatsLatestPostData(model),false);
 for(const field of ['views','likes','comments'])assert.equal(hasStatsLatestPostData({...model,[field]:1}),true);
});
test('ordinary WordPress chart preserves the final30 rows without changing full cached data',()=>{
 const post={...model,dayViews:Array.from({length:35},(_,index)=>({period:new Date(Date.UTC(2026,10,index+1)).toISOString().slice(0,10),views:index+1}))};
 const chart=statsLatestPostChart(post);assert.equal(chart.length,30);assert.equal(chart[0].views,6);assert.equal(chart.at(-1).views,35);
 chart[0].views=500;assert.equal(post.dayViews[5].views,6);assert.equal(post.dayViews.length,35);
});
test('actual platform adapter preserves Android text/plain raw URL and raw subject at the SDK boundary',async()=>{
 const request=statsLatestPostShare(model),context={ability:'round-owned'};
 assert.equal(request.mimeType,'text/plain');await shareStatsPost(context,request);
 assert.deepEqual(captured.at(-1),{record:{utd:'general.plain-text',content:model.url,title:model.title},context,options:{}});
 assert.equal(model.title,'  A &amp; <b>story</b>  ');
});
test('share launcher failures produce an actionable user message without exposing SDK internals',async()=>{
 failure=true;try{await assert.rejects(shareStatsPost({},statsLatestPostShare(model)),error=>error.message==='Could not open sharing. Please try again.');}finally{failure=false;}
 assert.equal(model.views,0);assert.equal(model.url,'https://paid.example/a?x=A%26B#fragment');
});
