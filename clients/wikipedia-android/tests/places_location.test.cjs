// Native adapter contract tests with mocked OS services; not device evidence.
'use strict';
const test=require('node:test'),assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path');
const ts=require(process.env.LTB_TYPESCRIPT||'C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');
function setup(){
 const events=[],locations=new Set(),directions=new Set(),config={permissions:[0,0],enabled:true,position:{latitude:40,longitude:116},compass:true};
 const geo={LocationRequestPriority:{FIRST_FIX:0},LocationRequestScenario:{UNSET:0},isLocationEnabled(){return config.enabled;},async getCurrentLocation(){return config.position;},on(type,request,callback){assert.equal(type,'locationChange');locations.add(callback);events.push('location on');},off(type,callback){assert(locations.has(callback));locations.delete(callback);events.push('location off');}};
 const sensor={SensorId:{ORIENTATION:256},on(id,callback){if(!config.compass)throw Error('unsupported sensor');directions.add(callback);events.push('compass on');},off(id,callback){assert(directions.has(callback));directions.delete(callback);events.push('compass off');}};
 const modules={'@ohos.geoLocationManager':{default:geo},'@ohos.sensor':{default:sensor},'@ohos.abilityAccessCtrl':{default:{createAtManager(){return {async requestPermissionsFromUser(){return {authResults:config.permissions};}};}}},'../core/Places':{validCoordinate(p){return Number.isFinite(p.lat)&&Number.isFinite(p.lon)&&Math.abs(p.lat)<=90&&Math.abs(p.lon)<=180;}}};
 const source=fs.readFileSync(path.join(__dirname,'../harmony/entry/src/main/ets/platform/PlacesLocation.ets'),'utf8'),compiled=ts.transpileModule(source,{compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2020}}),exports={};
 new Function('exports','require','console',compiled.outputText)(exports,name=>{assert(modules[name],name);return modules[name];},{info(){}});
 return {PlacesLocation:exports.PlacesLocation,events,locations,directions,config};
}
test('foreground location and compass subscriptions stop and resume with identical callbacks',()=>{
 const s=setup(),points=[],headings=[],errors=[],watch=new s.PlacesLocation();watch.start(p=>points.push(p),e=>errors.push(e),h=>headings.push(h));watch.start(p=>points.push(p),e=>errors.push(e),h=>headings.push(h));assert.equal(s.locations.size,1);assert.equal(s.directions.size,1);
 const callback=[...s.locations][0];callback({latitude:40,longitude:116});callback({latitude:999,longitude:116});assert.equal(points.length,1);[...s.directions][0]({alpha:Math.PI/2});assert.equal(headings[0],90);
 s.PlacesLocation.setForeground(false);assert.equal(s.locations.size,0);assert.equal(s.directions.size,0);callback({latitude:41,longitude:116});assert.equal(points.length,1);
 s.PlacesLocation.setForeground(true);assert.equal(s.locations.size,1);assert(s.locations.has(callback));watch.stop();watch.stop();assert.equal(s.locations.size,0);assert.equal(s.directions.size,0);s.PlacesLocation.setForeground(false);s.PlacesLocation.setForeground(true);assert.equal(s.locations.size,0);assert.deepEqual(errors,[]);
});
test('unavailable compass preserves real position updates and releases location',()=>{
 const s=setup();s.config.compass=false;const watch=new s.PlacesLocation(),points=[];watch.start(p=>points.push(p),e=>assert.fail(e));[...s.locations][0]({latitude:40,longitude:116});assert.equal(points.length,1);assert.equal(s.directions.size,0);watch.stop();assert.equal(s.locations.size,0);
});
test('location distinguishes denied permission, disabled service and invalid coordinates',async()=>{
 const s=setup();s.config.permissions=[-1,-1];await assert.rejects(s.PlacesLocation.current({}),/permission/);s.config.permissions=[0,-1];s.config.enabled=false;await assert.rejects(s.PlacesLocation.current({}),/Turn on device/);s.config.enabled=true;assert.deepEqual(await s.PlacesLocation.current({}),{lat:40,lon:116,globe:'earth'});s.config.position={latitude:NaN,longitude:116};await assert.rejects(s.PlacesLocation.current({}),/invalid position/);
});
