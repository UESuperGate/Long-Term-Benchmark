const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const ts = require(process.env.LTB_TYPESCRIPT || 'C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');
const tick = () => new Promise(resolve => setImmediate(resolve));

function harness({holdCreation=false,holdPreparation=false,holdPause=false} = {}) {
  const events = [],players = [],closed = [];
  let nextFile=0;
  let resumeCreation;
  const creating = new Promise(resolve => {resumeCreation=resolve;});
  let resumePause;
  const pausing = new Promise(resolve => {resumePause=resolve;});
  class Player {
    state='idle';duration=2000;currentTime=0;handlers=new Map();released=false;
    on(name,callback) {this.handlers.set(name,callback);}
    emit(name,value) {this.handlers.get(name)?.(value);}
    set fdSrc(value) {this.fd=value.fd;this.state='initialized';queueMicrotask(()=>this.emit('stateChange','initialized'));}
    async prepare() {if(!holdPreparation)this.prepared();}
    prepared() {this.state='prepared';this.emit('stateChange',this.state);}
    async play() {this.state='playing';this.emit('stateChange',this.state);}
    async pause() {if(holdPause)await pausing;this.state='paused';this.emit('stateChange',this.state);}
    seek(value) {this.currentTime=value;this.emit('seekDone',value);}
    async release() {this.released=true;this.state='released';this.emit('stateChange',this.state);}
  }
  const api = {};
  const source=fs.readFileSync(path.join(__dirname,'../harmony/entry/src/main/ets/platform/AttachmentAudioPlayer.ets'),'utf8');
  const js=ts.transpileModule(source,{compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2020}}).outputText;
  new Function('exports','require',js)(api,name=>{
    if(name==='@ohos.multimedia.media')return {default:{SeekMode:{SEEK_CLOSEST:0},async createAVPlayer(){
      if(holdCreation)await creating;
      const player=new Player();players.push(player);return player;
    }}};
    if(name==='@ohos.multimedia.audio')return {default:{InterruptHint:{INTERRUPT_HINT_PAUSE:1,INTERRUPT_HINT_STOP:2}}};
    if(name==='@ohos.file.fs')return {default:{OpenMode:{READ_ONLY:0},openSync(){return {fd:++nextFile};},
      statSync(){return {size:12};},closeSync(file){closed.push(file.fd);}}};
    throw new Error('Unexpected dependency '+name);
  });
  const controller=new api.AttachmentAudioPlayer(value=>events.push(value));
  return {controller,events,players,closed,resumeCreation,resumePause,
    newController:()=>new api.AttachmentAudioPlayer(value=>events.push(value))};
}

test('closing during native player creation releases the late instance and owned descriptor',async()=>{
  const h=harness({holdCreation:true});const opening=h.controller.open('/private/audio');
  const rejected=assert.rejects(opening,/closed/);
  await tick();await h.controller.close();h.resumeCreation();await rejected;
  assert.equal(h.players.length,1);assert.equal(h.players[0].released,true);assert.equal(h.players[0].fd,undefined);
  assert.deepEqual(h.closed,[1]);
});

test('closing during preparation rejects the waiter, closes the file and ignores stale native callbacks',async()=>{
  const h=harness({holdPreparation:true});const opening=h.controller.open('/private/audio');
  const rejected=assert.rejects(opening,/closed/);await tick();await h.controller.close();await rejected;
  const count=h.events.length;h.players[0].prepared();h.players[0].emit('timeUpdate',800);
  assert.equal(h.events.length,count);assert.deepEqual(h.closed,[1]);assert.equal(h.controller.snapshot().state,'idle');
});

test('playback seeks within duration and an audio interruption pauses the actual active instance',async()=>{
  const h=harness();await h.controller.open('/private/audio');await h.controller.play();
  h.players[0].emit('timeUpdate',300);assert.equal(h.controller.snapshot().positionMs,300);
  h.controller.seek(9000);assert.equal(h.controller.snapshot().positionMs,2000);
  h.controller.seek(-10);assert.equal(h.controller.snapshot().positionMs,0);
  h.players[0].emit('audioInterrupt',{hintType:1});await tick();
  assert.equal(h.controller.snapshot().state,'paused');
  await h.controller.close();assert.deepEqual(h.closed,[1]);
  assert.throws(()=>h.controller.seek(100),/current state/);
});

test('playing a different message pauses the previous attachment and serializes competing requests',async()=>{
  const h=harness();const other=h.newController();
  await h.controller.open('/private/first');await other.open('/private/second');
  await h.controller.play();await other.play();
  assert.equal(h.players[0].state,'paused');assert.equal(h.players[1].state,'playing');
  await Promise.all([h.controller.play(),other.play()]);
  assert.equal(h.players[0].state,'paused');assert.equal(h.players[1].state,'playing');
  await h.controller.close();await other.close();assert.deepEqual(h.closed,[1,2]);
});

test('closing a queued message while the previous audio pauses cannot start a released player',async()=>{
  const h=harness({holdPause:true});const other=h.newController();
  await h.controller.open('/private/first');await other.open('/private/second');await h.controller.play();
  const pending=other.play();const rejected=assert.rejects(pending,/closed/);
  await tick();await other.close();h.resumePause();await rejected;
  assert.equal(h.players[1].released,true);assert.equal(h.players[1].state,'released');
  assert.equal(h.players[0].state,'paused');await h.controller.close();
});
