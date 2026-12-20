'use strict';
const fs=require('node:fs'),path=require('node:path'),zlib=require('node:zlib'),assert=require('node:assert/strict'),crypto=require('node:crypto');
const ts=require(process.env.LTB_TYPESCRIPT||'C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');
const ROOT=path.resolve(__dirname,'../../..'),source=path.resolve(__dirname,'../harmony/entry/src/main/ets/core'),cache=new Map();
function load(name){if(cache.has(name))return cache.get(name);const exports={};cache.set(name,exports);new Function('exports','require',ts.transpileModule(fs.readFileSync(path.join(source,name+'.ts'),'utf8'),{compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2020}}).outputText)(exports,d=>load(d.replace('./','')));return exports;}
const {WordPress}=load('WordPress'),{mediaModel}=load('Content');
const out=path.resolve(process.argv[2]||'');assert.ok(process.argv[2],'Supply a new evidence directory');fs.mkdirSync(out,{recursive:false});
const endpoint='http://127.0.0.1:18767/blog/xmlrpc.php',password=fs.readFileSync(path.join(ROOT,'_sources/integration-services/private/wordpress-admin-password.txt'),'utf8').trim();
const report={passed:false,agentResult:false,kind:'real-vendor-media-variants-protocol',endpoint,steps:[],sources:{}};
for(const name of ['XmlRpc.ts','WordPress.ts','Content.ts']){const data=fs.readFileSync(path.join(source,name));report.sources[name]=crypto.createHash('sha256').update(data).digest('hex');fs.writeFileSync(path.join(out,name),data);}
fs.copyFileSync(__filename,path.join(out,'test-source.cjs'));
const transport={request:async(url,body)=>{assert.equal(url,endpoint);const response=await fetch(url,{method:'POST',headers:{'Content-Type':'text/xml; charset=UTF-8'},body,redirect:'error',signal:AbortSignal.timeout(60000)});return {status:response.status,body:await response.text()};}};
const api=new WordPress(transport,{endpoint,username:'MigrationAdmin',password});
function step(name,detail={}){report.steps.push({name,passed:true,...detail});console.log('PASS '+name);}
function crc32(buf){let c=~0;for(let i=0;i<buf.length;i++){c^=buf[i];for(let k=0;k<8;k++)c=(c>>>1)^(0xedb88320&-(c&1));}return ~c>>>0;}
function chunk(type,data){const len=Buffer.alloc(4);len.writeUInt32BE(data.length);const typeBuf=Buffer.from(type);const body=Buffer.concat([typeBuf,data]);const crc=Buffer.alloc(4);crc.writeUInt32BE(crc32(body));return Buffer.concat([len,body,crc]);}
function pngRGBA(width,height){
  const raw=Buffer.alloc((width*4+1)*height);
  for(let y=0;y<height;y++){raw[y*(width*4+1)]=0;for(let x=0;x<width;x++){const i=y*(width*4+1)+1+x*4;raw[i]=x%256;raw[i+1]=y%256;raw[i+2]=128;raw[i+3]=255;}}
  const ihdr=Buffer.alloc(13);ihdr.writeUInt32BE(width,0);ihdr.writeUInt32BE(height,4);ihdr[8]=8;ihdr[9]=6;
  return Buffer.concat([Buffer.from([137,80,78,71,13,10,26,10]),chunk('IHDR',ihdr),chunk('IDAT',zlib.deflateSync(raw,{level:9})),chunk('IEND',Buffer.alloc(0))]);
}
(async()=>{
  let media='';
  try{
    const sites=await api.sites();const site=sites[0].id;step('authenticated-sites',{site});
    const bytes=pngRGBA(640,480);const uploaded=await api.upload(site,'variants-'+Date.now()+'.png','image/png',bytes.toString('base64'));
    media=String(uploaded.id);assert.ok(media&&media!=='undefined');step('uploaded-large-png',{mediaId:media});
    const item=mediaModel(await api.mediaItem(site,media));
    fs.writeFileSync(path.join(out,'media-item.json'),JSON.stringify(item,null,2));
    assert.equal(item.width,640);assert.equal(item.height,480);
    assert.ok(item.sizes.length>=1,'expected generated size variants');
    assert.ok(item.sizes.some(size=>size.name==='thumbnail'),'missing thumbnail');
    for(const size of item.sizes){
      assert.ok(size.width>0&&size.height>0&&size.url);
      const response=await fetch(size.url,{redirect:'error',signal:AbortSignal.timeout(30000)});
      assert.equal(response.status,200,'variant '+size.name);
    }
    step('variants-verified',{count:item.sizes.length,names:item.sizes.map(size=>size.name)});
    report.nativeMediaVariants={mediaId:media,original:{width:item.width,height:item.height},variants:item.sizes};
    report.passed=true;
  }catch(error){report.error=String(error.stack||error).split(password).join('[redacted]');process.exitCode=1;}
  finally{
    try{if(media)await api.deletePost((await api.sites())[0].id,media);step('cleanup');}catch(error){report.cleanupError=String(error).split(password).join('[redacted]');report.passed=false;process.exitCode=1;}
    fs.writeFileSync(path.join(out,'report.json'),JSON.stringify(report,null,2));
    if(report.error)console.error(report.error);
    else console.log(JSON.stringify({passed:report.passed,agentResult:false,variants:report.nativeMediaVariants},null,2));
  }
})();
