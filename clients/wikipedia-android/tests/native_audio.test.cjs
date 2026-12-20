'use strict';
const test=require('node:test'),assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path');
const ts=require('C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');
const tick=()=>new Promise(resolve=>setImmediate(resolve));
function harness(){
 const players=[],pending=[],states=[],cache=new Map();
 class Player {
  events={};prepared=0;played=0;released=0;paused=0;volumes=[];releaseGate=null;
  on(name,fn){this.events[name]=fn;}emit(name,value){this.events[name]?.(value);}
  async pause(){this.paused++;this.emit('stateChange','paused');}async setVolume(value){this.volumes.push(value);}async prepare(){this.prepared++;}async play(){this.played++;}async release(){this.released++;if(this.releaseGate)await this.releaseGate;}
 }
 const media={createAVPlayer(){return new Promise(resolve=>pending.push(()=>{const p=new Player();players.push(p);resolve(p);}));}};
 function load(file){if(cache.has(file))return cache.get(file);const exports={};cache.set(file,exports);const code=ts.transpileModule(fs.readFileSync(file,'utf8'),{compilerOptions:{target:ts.ScriptTarget.ES2020,module:ts.ModuleKind.CommonJS}}).outputText;new Function('exports','require',code)(exports,name=>{if(name==='@ohos.multimedia.media')return {default:media};if(name==='@ohos.multimedia.audio')return {default:{StreamUsage:{STREAM_USAGE_AUDIOBOOK:12},InterruptMode:{INDEPENDENT_MODE:1},InterruptForceType:{INTERRUPT_FORCE:0},InterruptHint:{INTERRUPT_HINT_STOP:3,INTERRUPT_HINT_PAUSE:2,INTERRUPT_HINT_DUCK:4,INTERRUPT_HINT_UNDUCK:5}}};const p=path.resolve(path.dirname(file),name);return load(fs.existsSync(p+'.ts')?p+'.ts':p+'.ets');});return exports;}
 const Type=load(path.resolve(__dirname,'../harmony/entry/src/main/ets/platform/PronunciationPlayer.ets')).PronunciationPlayer;
 const audio=new Type(()=>states.push(audio.state));return {audio,players,pending,states};
}
const url='https://upload.wikimedia.org/wikipedia/commons/a/a1/Pronunciation.ogg';
test('native audio prepares and plays only from native state transitions, tracks progress and releases at completion',async()=>{
 const h=harness(),start=h.audio.toggle(url);await tick();h.pending.shift()();await start;const p=h.players[0];assert.equal(p.played,0);assert.equal(p.url,url);
 p.emit('stateChange','initialized');await tick();assert.equal(p.prepared,1);p.emit('stateChange','prepared');await tick();assert.equal(p.played,1);p.emit('stateChange','playing');p.emit('timeUpdate',250);assert.equal(h.audio.position,250);assert.equal(h.audio.state,'playing');
 p.emit('stateChange','completed');await tick();assert.equal(p.released,1);assert.equal(h.audio.state,'completed');
});
test('background/navigation stop cancels an unfinished creation before any playback',async()=>{
 const h=harness(),start=h.audio.toggle(url);await tick();await h.audio.stop();h.pending.shift()();await start;const p=h.players[0];assert.equal(p.released,1);assert.equal(p.prepared,0);assert.equal(p.played,0);assert.equal(h.audio.state,'idle');
});
test('second tap stops loading and late callbacks cannot restart a released player',async()=>{
 const h=harness(),start=h.audio.toggle(url);await tick();h.pending.shift()();await start;const p=h.players[0];await h.audio.toggle(url);p.emit('stateChange','prepared');p.emit('stateChange','playing');await tick();assert.equal(p.played,0);assert.equal(p.released,1);assert.equal(h.audio.state,'idle');
});
test('completion release cannot overwrite a newer playback generation and errors release resources',async()=>{
 const h=harness();let start=h.audio.toggle(url);await tick();h.pending.shift()();await start;const old=h.players[0];let released;old.releaseGate=new Promise(r=>released=r);old.emit('stateChange','completed');
 start=h.audio.toggle(url);await tick();h.pending.shift()();await start;const current=h.players[1];current.emit('stateChange','playing');released();await tick();assert.equal(h.audio.state,'playing');
 current.emit('error',new Error('decoder unsupported'));await tick();assert.equal(h.audio.state,'error');assert.equal(h.audio.error,'decoder unsupported');assert.equal(current.released,1);
 await assert.rejects(h.audio.toggle('file:///private/test.ogg'),/Unsupported/);assert.equal(h.players.length,2);
});

test('audio focus uses speech usage and independent mode, handles forced/shared pause and volume hints',async()=>{
 const h=harness(),start=h.audio.toggle(url);await tick();h.pending.shift()();await start;const p=h.players[0];p.emit('stateChange','initialized');await tick();assert.equal(p.audioRendererInfo.usage,12);p.emit('stateChange','prepared');await tick();assert.equal(p.audioInterruptMode,1);p.emit('stateChange','playing');
 p.emit('audioInterrupt',{forceType:1,hintType:4});p.emit('audioInterrupt',{forceType:1,hintType:5});await tick();assert.deepEqual(p.volumes,[.2,1]);
 p.emit('audioInterrupt',{forceType:0,hintType:2});assert.equal(p.paused,0);assert.equal(h.audio.state,'paused');p.emit('audioInterrupt',{forceType:1,hintType:2});await tick();assert.equal(p.paused,1);
 p.emit('audioInterrupt',{forceType:0,hintType:1});await tick();assert.equal(p.played,1);
 p.emit('audioInterrupt',{forceType:0,hintType:3});await tick();assert.equal(p.released,1);assert.equal(h.audio.state,'idle');
 p.emit('audioInterrupt',{forceType:1,hintType:4});await tick();assert.deepEqual(p.volumes,[.2,1]);
});
test('a deliberate pronunciation tap restarts after focus pause, while late old hints cannot stop it',async()=>{
 const h=harness();let start=h.audio.toggle(url);await tick();h.pending.shift()();await start;const old=h.players[0];old.emit('audioInterrupt',{forceType:0,hintType:2});start=h.audio.toggle(url);await tick();h.pending.shift()();await start;assert.equal(old.released,1);assert.equal(h.players.length,2);old.emit('audioInterrupt',{forceType:0,hintType:3});await tick();assert.equal(h.players[1].released,0);
});
