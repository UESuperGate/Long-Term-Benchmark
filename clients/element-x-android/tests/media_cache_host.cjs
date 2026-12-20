// Execute the actual TypeScript cache against real owned host files. Platform
// adapters are synthetic; this does not replace OHOS SHA/filesystem execution.
const fs=require('fs'),path=require('path'),crypto=require('crypto'),vm=require('vm');
const ts=require('D:/Envs/Huawei/Sdk/default/openharmony/ets/build-tools/ets-loader/node_modules/typescript/lib/typescript.js');
const source=process.argv[2],out=process.argv[3],runtime=path.join(out,'owned-runtime');
fs.mkdirSync(runtime);const fds=new Set();let failRead=false,zeroRead=false,failWrite=false;
const platformFs={OpenMode:{READ_ONLY:0,CREATE:1,READ_WRITE:2,TRUNC:4},
 accessSync:p=>fs.existsSync(p),readTextSync:p=>{if(failRead)throw Error('Owned storage read failed');return fs.readFileSync(p,'utf8');},
 openSync:(p,mode)=>{const fd=fs.openSync(p,mode?'w+':'r');fds.add(fd);return {fd};},
 closeSync:file=>{const fd=typeof file==='number'?file:file.fd;fs.closeSync(fd);fds.delete(fd);},
 statSync:value=>typeof value==='number'?fs.fstatSync(value):fs.statSync(value),
 readSync:(fd,buffer,options)=>zeroRead?0:fs.readSync(fd,Buffer.from(buffer),0,Math.min(options.length,31789),null),
 writeSync:(fd,buffer)=>{if(failWrite)throw Error('Owned manifest write failed');return fs.writeSync(fd,Buffer.from(buffer),0,Math.min(buffer.byteLength,13),null);},
 fsyncSync:fd=>fs.fsyncSync(fd),unlinkSync:p=>fs.unlinkSync(p),renameSync:(a,b)=>fs.renameSync(a,b)};
const platformCrypto={createMd:algorithm=>{if(algorithm!=='SHA256')throw Error('Unexpected digest');const hash=crypto.createHash('sha256');return {update:async blob=>{hash.update(Buffer.from(blob.data));},digest:async()=>({data:new Uint8Array(hash.digest())})};}};
const platformUtil={TextEncoder:class{encodeInto(text){return new TextEncoder().encode(text);}}};
const compiled=ts.transpileModule(fs.readFileSync(source,'utf8'),{compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2020},reportDiagnostics:true});
if(compiled.diagnostics?.some(d=>d.category===ts.DiagnosticCategory.Error))throw Error('Actual cache source did not transpile');
fs.writeFileSync(path.join(out,'compiled-source.js'),compiled.outputText);
function load(){const exports={};vm.runInNewContext(compiled.outputText,{exports,module:{exports},require:name=>{
 if(name==='@ohos.file.fs')return {default:platformFs};if(name==='@ohos.security.cryptoFramework')return {default:platformCrypto};if(name==='@ohos.util')return {default:platformUtil};throw Error('Unexpected source dependency');
 },Uint8Array,ArrayBuffer,Map,Promise,console});return exports.MediaCache;}
let checks=0;const expect=value=>{checks++;if(!value)throw Error('Actual cache controller check '+checks);};
async function rejects(action){let rejected=false;try{await action();}catch(_error){rejected=true;}expect(rejected);expect(fds.size===0);}
const payload=Buffer.alloc(131079);for(let i=0;i<payload.length;i++)payload[i]=i%251;
const expected=crypto.createHash('sha256').update(payload).digest('hex');let downloads=0;
const download=async filename=>{downloads++;const target=path.join(runtime,filename);fs.writeFileSync(target,payload);return target.replace(/\\/g,'/');};
const directory=runtime.replace(/\\/g,'/'); // Prefix a Unix-looking root only in a Windows host fixture.
const apiDirectory=process.platform==='win32'?directory.slice(2):directory;
const downloadForApi=async filename=>{await download(filename);return apiDirectory+'/'+filename;};
// OHOS absolute paths are rooted on the current Windows drive for this test.
const report={passed:false,syntheticPlatform:true,sdkPass:false,devicePass:false,completeTaskPass:false};
(async()=>{try{
 let Cache=load();let result=await Cache.resolve(apiDirectory,'store-a','$event-a',downloadForApi);expect(downloads===1);expect(crypto.createHash('sha256').update(fs.readFileSync(result)).digest('hex')===expected);expect(fds.size===0);
 const metadata=result+'.json';let record=JSON.parse(fs.readFileSync(metadata,'utf8'));expect(record.sha256===expected&&record.size===payload.length);expect(!fs.existsSync(metadata+'.tmp'));
 Cache=load();expect(await Cache.resolve(apiDirectory,'store-a','$event-a',async()=>{throw Error('Network offline');})===result);expect(downloads===1);
 let corrupt=Buffer.from(payload);corrupt[0]^=255;fs.writeFileSync(result,corrupt);await Cache.resolve(apiDirectory,'store-a','$event-a',downloadForApi);expect(downloads===2);
 fs.writeFileSync(metadata,'{broken');await Cache.resolve(apiDirectory,'store-a','$event-a',downloadForApi);expect(downloads===3);
 record=JSON.parse(fs.readFileSync(metadata,'utf8'));record.identity='different-owner';fs.writeFileSync(metadata,JSON.stringify(record));await Cache.resolve(apiDirectory,'store-a','$event-a',downloadForApi);expect(downloads===4);
 fs.writeFileSync(result,Buffer.alloc(0));await Cache.resolve(apiDirectory,'store-a','$event-a',downloadForApi);expect(downloads===5);
 failRead=true;await rejects(()=>Cache.resolve(apiDirectory,'store-a','$event-a',downloadForApi));failRead=false;expect(downloads===5);
 await rejects(()=>Cache.resolve(apiDirectory,'store-a','$missing',async()=>{throw Error('Network unavailable');}));
 await rejects(()=>Cache.resolve(apiDirectory,'store-a','$wrong-path',async()=>apiDirectory+'/unrelated'));
 zeroRead=true;await rejects(()=>Cache.resolve(apiDirectory,'store-a','$event-a',downloadForApi));zeroRead=false;expect(downloads===6);
 let release;const gate=new Promise(resolve=>release=resolve);let concurrent=0;const gated=async filename=>{concurrent++;await gate;return downloadForApi(filename);};
 const first=Cache.resolve(apiDirectory,'store-a','$concurrent',gated),second=Cache.resolve(apiDirectory,'store-a','$concurrent',gated);
 await new Promise(resolve=>setTimeout(resolve,5));expect(concurrent===1);release();const values=await Promise.all([first,second]);expect(values[0]===values[1]);expect(fds.size===0);
 const other=await Cache.resolve(apiDirectory,'store-b','$event-a',downloadForApi);expect(other!==result);const otherEvent=await Cache.resolve(apiDirectory,'store-a','$event-b',downloadForApi);expect(otherEvent!==result&&otherEvent!==other);
 failWrite=true;await rejects(()=>Cache.resolve(apiDirectory,'store-a','$write-failure',downloadForApi));failWrite=false;expect(!fs.readdirSync(runtime).some(name=>name.endsWith('.tmp')));
 await Cache.resolve(apiDirectory,'store-a','$write-failure',downloadForApi);expect(fds.size===0);
 await rejects(()=>Cache.resolve(apiDirectory,'store-a','local-echo',downloadForApi));await rejects(()=>Cache.resolve('relative','store-a','$event-a',downloadForApi));
 report.passed=true;report.checks=checks;report.coldOfflineFullHashReuse=true;report.corruptionRedownload=true;report.unknownStorageErrorFailClosed=true;report.concurrentDownloadDeduplicated=true;
}catch(error){report.errorType=error.name;report.errorSummary=error.message;}
finally{
 for(const fd of fds){try{fs.closeSync(fd);}catch(_error){}}report.openOwnedDescriptorsAbsent=fds.size===0;
 for(const name of fs.readdirSync(runtime)){const target=path.join(runtime,name);if(!fs.lstatSync(target).isFile())throw Error('Unexpected owned host directory member');fs.unlinkSync(target);}fs.rmdirSync(runtime);
 report.ownedHostRuntimeAbsent=!fs.existsSync(runtime);fs.writeFileSync(path.join(out,'result.json'),JSON.stringify(report,null,2)+'\n');console.log(JSON.stringify(report));process.exitCode=report.passed?0:1;
}})();
