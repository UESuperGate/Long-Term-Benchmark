const assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path'),test=require('node:test');
const ts=require(path.join(process.env.DEVECO_STUDIO||'C:/Program Files/Huawei/DevEco Studio','tools/hvigor/hvigor/node_modules/typescript'));
const core=path.join(__dirname,'../harmony/entry/src/main/ets/core');
const cache={};
function load(name){
 if(cache[name])return cache[name];
 const exports={};cache[name]=exports;
 new Function('exports','require',ts.transpileModule(fs.readFileSync(path.join(core,name+'.ts'),'utf8'),{
  compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2020}}).outputText)(exports,n=>load(n.replace('./','')));
 return exports;
}
const {BackupCompressionSchedule,legacyBackupPaddedSize}=load('BackupCompressionSchedule');
// Explicit provider doubles test block scheduling. Native gzip and SDK sizing
// are independently required device checks; these tests do not claim them.
class Output {
 compressedBytes=1000;plain=0;events=[];parts=[];
 async write(bytes){this.parts.push(Buffer.from(bytes));this.plain+=bytes.length;}
 async fullFlush(){this.events.push(['flush',this.plain]);}
 async finish(){this.events.push(['gzip-finished']);}
 async appendPadding(n){this.events.push(['padding',n]);}
}
test('legacy bucket sizing matches 13 exact frozen-source host JVM results',()=>{
 const fixture=JSON.parse(fs.readFileSync(path.join(__dirname,'fixtures/backup-8284-padding-reference.json'),'utf8'));
 assert.equal(fixture.androidVersion,'8.28.4');
 for(const row of fixture.vectors)assert.equal(legacyBackupPaddedSize(row.compressedBytes),row.paddedBytes);
 for(const n of [-1,NaN,Infinity,Number.MAX_SAFE_INTEGER+1])assert.throws(()=>legacyBackupPaddedSize(n));
});
test('8.28 keeps one gzip stream and appends bucket padding once after its footer',async()=>{
 const output=new Output();output.compressedBytes=1000;
 const schedule=new BackupCompressionSchedule('8.28.4',output,null);
 await schedule.writeHeader(Uint8Array.from([8,1]));
 await schedule.writeFrame(new Uint8Array(5),'account');
 await schedule.writeFrame(new Uint8Array(2500),'chatItem');
 await schedule.finish();await schedule.finish();
 assert.deepEqual(output.events,[['gzip-finished'],['padding',legacyBackupPaddedSize(1000)-1000]]);
 assert.equal(schedule.uncompressedBytes,3+6+2502);
 await assert.rejects(schedule.writeFrame(new Uint8Array(1),'other'));
});
test('8.30 compresses header/account/each recipient independently and excludes them from chat sensitivity',async()=>{
 const output=new Output(),calls=[];
 const sizing={flushInterval(){return 8192},paddingSize(a,b){calls.push([a,b]);return 73}};
 const schedule=new BackupCompressionSchedule('8.30.0',output,sizing);
 await schedule.writeHeader(new Uint8Array(4));
 await schedule.writeFrame(new Uint8Array(6),'account');
 await schedule.writeFrame(new Uint8Array(50000),'recipient');
 await schedule.finish();
 assert.deepEqual(output.events.slice(0,3),[['flush',5],['flush',12],['flush',50015]]);
 assert.equal(schedule.largestBlockBytes,0);
 assert.deepEqual(calls,[[0,1000]]);
 assert.deepEqual(output.events.slice(-2),[['gzip-finished'],['padding',73]]);
});
test('growing native interval is rechecked at the old boundary; first chat region resets metadata history',async()=>{
 const output=new Output(),positions=[];
 const sizing={flushInterval(position,estimate){positions.push([position,estimate]);return position<1000?1000:2000},paddingSize(){return 11}};
 const schedule=new BackupCompressionSchedule('8.30.0',output,sizing,5000);
 await schedule.writeHeader(new Uint8Array(4));
 await schedule.writeFrame(new Uint8Array(6),'account');
 await schedule.writeFrame(new Uint8Array(7),'recipient');
 await schedule.writeFrame(new Uint8Array(2500),'chatItem');
 assert.deepEqual(output.events,[['flush',5],['flush',12],['flush',20],['flush',2020]]);
 assert.equal(schedule.largestBlockBytes,2000);
 assert.ok(positions.every(row=>row[1]===5000));
 assert.ok(positions.some(row=>row[0]===1000));
 assert.ok(positions.some(row=>row[0]===2000));
 await schedule.finish();
 assert.deepEqual(output.events.at(-1),['padding',11]);
});
test('invalid native schedule or failed sink cannot produce final padding or resume a partial export',async()=>{
 assert.throws(()=>new BackupCompressionSchedule('7.40.2',new Output(),null));
 assert.throws(()=>new BackupCompressionSchedule('8.30.0',new Output(),null));
 const output=new Output();
 const schedule=new BackupCompressionSchedule('8.30.0',output,{flushInterval(){return 0},paddingSize(){assert.fail()}});
 await schedule.writeHeader(new Uint8Array(2));
 await assert.rejects(schedule.writeFrame(new Uint8Array(2),'chatItem'));
 await assert.rejects(schedule.finish());
 assert.ok(!output.events.some(row=>row[0]==='padding'));
 const broken=new Output();broken.write=async()=>{throw Error('owned sink failed')};
 const failed=new BackupCompressionSchedule('8.28.4',broken,null);
 await assert.rejects(failed.writeHeader(new Uint8Array(1)),/owned sink failed/);
 await assert.rejects(failed.finish());
});
