'use strict';
const fs=require('node:fs'),path=require('node:path'),crypto=require('node:crypto');
const root=path.resolve(__dirname,'../../../..');
const modules=path.join(root,'_sources/wordpress-gutenberg-mobile-v11070/gutenberg/node_modules');
const esbuild=require(path.join(modules,'esbuild'));
const output=path.join(root,'clients/wordpress-android/harmony/entry/src/main/ets/core/vendor/WordPressHtmlText.js');
const result=esbuild.buildSync({entryPoints:[path.join(__dirname,'entry.mjs')],nodePaths:[modules],bundle:true,
 platform:'browser',format:'esm',target:'es2020',outfile:output,metafile:true,legalComments:'inline',write:true,absWorkingDir:root});
fs.writeFileSync(path.join(__dirname,'bundle-metafile.json'),JSON.stringify(result.metafile,null,2)+'\n');
const inputs={},packages=new Map();
for(const filename of Object.keys(result.metafile.inputs)){
 const absolute=path.resolve(root,filename);inputs[path.relative(root,absolute)]=crypto.createHash('sha256').update(fs.readFileSync(absolute)).digest('hex');
 let folder=path.dirname(absolute);
 while(folder!==path.dirname(folder)){
  const manifest=path.join(folder,'package.json');
  if(fs.existsSync(manifest)){const info=JSON.parse(fs.readFileSync(manifest,'utf8'));if(info.name){packages.set(info.name,{name:info.name,version:info.version,license:info.license,path:path.relative(root,folder)});break;}}
  folder=path.dirname(folder);
 }
}
const licenses=path.join(root,'clients/wordpress-android/harmony/entry/src/main/resources/rawfile/licenses/wordpress-html-text');
fs.mkdirSync(licenses,{recursive:true});
for(const item of packages.values()){
 if(!['parse5','entities'].includes(item.name))throw new Error('Unexpected parser dependency '+item.name);
 const folder=path.resolve(root,item.path),license=fs.readdirSync(folder).find(name=>/^license(?:\.|$)/i.test(name));
 if(!license)throw new Error('Missing dependency license');
 fs.copyFileSync(path.join(folder,license),path.join(licenses,item.name+'-LICENSE.txt'));
}
fs.writeFileSync(path.join(__dirname,'provenance.json'),JSON.stringify({bundler:{name:'esbuild',version:esbuild.version},
 runtimePackages:[...packages.values()],inputSha256:inputs,output:path.relative(root,output),
 outputSha256:crypto.createHash('sha256').update(fs.readFileSync(output)).digest('hex'),
 sourceSemantics:'CommonsText1.10.0 HTML4 unescape, Jsoup1.16.2 traversal/tag metadata and InHeadNoscript; parse5 full HTML5 tokenizer/tree builder'},null,2)+'\n');
console.log(JSON.stringify({bundled:true,runtimePackages:[...packages.values()].map(({name,version})=>({name,version}))}));
