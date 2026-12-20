import fs from 'node:fs';
import path from 'node:path';
import crypto from 'node:crypto';
import assert from 'node:assert/strict';
import {createRequire} from 'node:module';
import {pathToFileURL} from 'node:url';
const require=createRequire(import.meta.url),ts=require('C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');
const root=path.resolve(path.dirname(new URL(import.meta.url).pathname.replace(/^\/(.:)/,'$1')),'../../..');
const out=path.resolve(process.argv[2]);fs.mkdirSync(out,{recursive:false});
const core=path.join(root,'clients/wordpress-android/harmony/entry/src/main/ets/core');
const modules={};
for(const name of ['WordPressReaderTitle','WordPressReaderBody']){
 const source=path.join(core,'vendor',name+'.js'),dest=path.join(out,name+'.mjs');fs.copyFileSync(source,dest);
 modules['./vendor/'+name]=await import(pathToFileURL(dest));
}
const source=path.join(core,'ReaderPresentation.ts'),exports={};
new Function('exports','require',ts.transpileModule(fs.readFileSync(source,'utf8'),{compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2020}}).outputText)(exports,name=>{assert(modules[name],name);return modules[name];});
const checks=[];
const post={rawTitle:'&amp;amp;',excerpt:'<p>A</p><p>B</p>',content:'<p>Complete body</p><iframe src="https://video.example/a"></iframe>',jetpack:true,useExcerpt:true};
const first=exports.readerPostSource(post);
assert.deepEqual(first,{title:'&amp;',excerpt:'A\nB',sourceContent:'A\nB',usesExcerpt:true});checks.push('original conditional title and distinct original excerpt');
assert.equal(exports.readerPostSource({...post,jetpack:false}).sourceContent,post.content);checks.push('ordinary WordPress preserves full original body');
assert.equal(exports.readerPostSource({...post,useExcerpt:false}).sourceContent,post.content);checks.push('Jetpack opt-out preserves full body');
assert.equal(exports.readerPostSource({...post,excerpt:' &nbsp; '}).sourceContent,post.content);checks.push('normalized empty excerpt falls back to full body');
const html=exports.readerHtmlShell('<p>Prepared body</p>',{cssUrl:'https://wordpress.com/calypso/reader-mobile.css?1000',rtlOrMixed:true,tiledGallery:true,wideDisplay:true,sansSerif:false,marginPx:16,textColor:'#111',greyMediumDark:'#222',greyExtraLight:'#eee',greyDisabled:'#bbb',greyLight:'#999',linkColor:'#2271b1',scriptUrls:['https://public.example/support.js']});
assert(html.includes("<html dir='rtl'")&&html.includes('Prepared body')&&html.includes('support.js')&&html.includes('reader-mobile.css?1000'));checks.push('full original shell receives explicit platform values');
const files=[source,...['WordPressReaderTitle','WordPressReaderBody'].map(name=>path.join(core,'vendor',name+'.js'))];
const report={passed:true,checks,nativeReaderUiPassed:false,sourceHashes:Object.fromEntries(files.map(file=>[path.relative(root,file),crypto.createHash('sha256').update(fs.readFileSync(file)).digest('hex')])),boundary:'Production source projections/full shell with original generated modules; original source codecs calibrated independently to real Android. Body preparation/media/native Harmony Bidi/UI still pending.'};
fs.writeFileSync(path.join(out,'report.json'),JSON.stringify(report,null,2)+'\n');console.log(JSON.stringify({passed:true,checks:checks.length}));
