import sensor from '@ohos.sensor';
import common from '@ohos.app.ability.common';
import abilityAccessCtrl from '@ohos.abilityAccessCtrl';
import geoLocationManager from '@ohos.geoLocationManager';
import { validCoordinate } from '../core/Places';
import { Coordinate } from '../core/WikiModel';
export class PlacesLocation {
 private static watches:PlacesLocation[]=[];
 private static foreground:boolean=true;
 private active:boolean=false;
 private subscribed:boolean=false;
 private compassSubscribed:boolean=false;
 private firstUpdate:boolean=false;
 private heading:(degrees:number)=>void=(_degrees:number):void=>{};
 private orientation:(response:sensor.OrientationResponse)=>void=(response:sensor.OrientationResponse):void=>{if(this.active&&PlacesLocation.foreground&&Number.isFinite(response.alpha))this.heading(((response.alpha*180/Math.PI)%360+360)%360);};
 private receive:(point:Coordinate)=>void=(_point:Coordinate):void=>{};
 private failure:(message:string)=>void=(_message:string):void=>{};
 private callback:(location:geoLocationManager.Location)=>void=(location:geoLocationManager.Location):void=>{
  const point:Coordinate={lat:location.latitude,lon:location.longitude,globe:'earth'};
  if(this.active&&PlacesLocation.foreground&&validCoordinate(point)){if(!this.firstUpdate){this.firstUpdate=true;console.info('Wikipedia Places: location update received');}this.receive(point);}
 };
 static setForeground(value:boolean):void {PlacesLocation.foreground=value;PlacesLocation.watches.forEach((watch)=>{if(value)watch.subscribe();else watch.unsubscribe();});}
 start(receive:(point:Coordinate)=>void,failure:(message:string)=>void,heading:(degrees:number)=>void=(_degrees:number):void=>{}):void {
  this.receive=receive;this.failure=failure;this.heading=heading;
  if(!this.active){this.active=true;PlacesLocation.watches.push(this);}
  this.subscribe();
 }
 stop():void {this.active=false;this.unsubscribe();PlacesLocation.watches=PlacesLocation.watches.filter((watch)=>watch!==this);}
 private subscribe():void {
  if(!this.active||this.subscribed||!PlacesLocation.foreground)return;
  try{geoLocationManager.on('locationChange',{priority:geoLocationManager.LocationRequestPriority.FIRST_FIX,scenario:geoLocationManager.LocationRequestScenario.UNSET,timeInterval:5,distanceInterval:1,maxAccuracy:0},this.callback);this.subscribed=true;this.firstUpdate=false;console.info('Wikipedia Places: location subscribed');
   try{sensor.on(sensor.SensorId.ORIENTATION,this.orientation,{interval:200000000});this.compassSubscribed=true;console.info('Wikipedia Places: compass subscribed');}catch(_){console.info('Wikipedia Places: compass unavailable');}}
  catch(error){this.failure((error as Error).message);}
 }
 private unsubscribe():void {
  if(this.compassSubscribed){try{sensor.off(sensor.SensorId.ORIENTATION,this.orientation);this.compassSubscribed=false;console.info('Wikipedia Places: compass unsubscribed');}catch(error){this.failure((error as Error).message);}}
  if(!this.subscribed)return;
  try{geoLocationManager.off('locationChange',this.callback);this.subscribed=false;console.info('Wikipedia Places: location unsubscribed');}catch(error){this.failure((error as Error).message);}
 }

 static async current(context:common.UIAbilityContext):Promise<Coordinate>{
  const permissions=await abilityAccessCtrl.createAtManager().requestPermissionsFromUser(context,['ohos.permission.APPROXIMATELY_LOCATION','ohos.permission.LOCATION']);
  if(permissions.authResults[0]!==0)throw new Error('Location permission was not granted. You can still search places or move the map.');
  if(!geoLocationManager.isLocationEnabled())throw new Error('Turn on device location to find articles near you.');
  const location=await geoLocationManager.getCurrentLocation({priority:geoLocationManager.LocationRequestPriority.FIRST_FIX,scenario:geoLocationManager.LocationRequestScenario.UNSET,maxAccuracy:0,timeoutMs:15000});
  const point:Coordinate={lat:location.latitude,lon:location.longitude,globe:'earth'};if(!validCoordinate(point))throw new Error('The location service returned an invalid position.');return point;
 }
}
