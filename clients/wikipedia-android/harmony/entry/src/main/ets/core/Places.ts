import { Article, Coordinate, StateStorage, validLanguage } from './WikiModel';
export interface MapPosition {lat:number;lon:number;zoom:number;}
export interface MapViewport extends MapPosition {latitudeSpan:number;longitudeSpan:number;}
export interface PlacesState {language:string;position:MapPosition;list:boolean;}
export function validCoordinate(point:Coordinate):boolean {return Number.isFinite(point.lat)&&Number.isFinite(point.lon)&&Math.abs(point.lat)<=90&&Math.abs(point.lon)<=180&&(!point.globe||point.globe==='earth');}
export function mapRadius(latitudeSpan:number):number {if(!Number.isFinite(latitudeSpan)||latitudeSpan<0)throw new Error('Invalid map extent');return Math.max(10,Math.min(10000,Math.trunc(111132*latitudeSpan/2)));}
export function coordinateDistance(a:Coordinate,b:Coordinate):number {
 if(!validCoordinate(a)||!validCoordinate(b))throw new Error('Invalid coordinate');
 const r=Math.PI/180,dlat=(b.lat-a.lat)*r,dlon=(b.lon-a.lon)*r,h=Math.sin(dlat/2)**2+Math.cos(a.lat*r)*Math.cos(b.lat*r)*Math.sin(dlon/2)**2;
 return 6371000*2*Math.atan2(Math.sqrt(h),Math.sqrt(Math.max(0,1-h)));
}
export function nearbyOrder(pages:Article[],location:Coordinate|null):Article[] {const result=pages.filter((page)=>page.coordinates?.some(validCoordinate));if(location&&validCoordinate(location))result.sort((a,b)=>coordinateDistance(location,a.coordinates!.find(validCoordinate)!)-coordinateDistance(location,b.coordinates!.find(validCoordinate)!));return result;}
export function shouldQueryMap(previous:MapViewport|null,next:MapViewport):boolean {
 if(!validCoordinate(next)||!Number.isFinite(next.zoom)||next.zoom<3||next.zoom>20)return false;
 if(!previous)return true;
 const longitudeDelta=Math.min(Math.abs(next.lon-previous.lon),360-Math.abs(next.lon-previous.lon));
 return Math.abs(next.lat-previous.lat)>=next.latitudeSpan*.2||longitudeDelta>=next.longitudeSpan*.2||Math.abs(next.zoom-previous.zoom)>=.5;
}
export class PlacesPreferences {
 constructor(private storage:StateStorage){}
 async load(language:string):Promise<PlacesState>{
  const fallback:PlacesState={language:validLanguage(language),position:{lat:0,lon:0,zoom:2},list:false};
  try{const raw=await this.storage.read();if(!raw)return fallback;const state=JSON.parse(raw) as PlacesState;validLanguage(state.language);if(!validCoordinate(state.position)||!Number.isFinite(state.position.zoom)||state.position.zoom<0||state.position.zoom>20)return fallback;return {language:state.language,position:state.position,list:state.list===true};}catch(_){return fallback;}
 }
 async save(state:PlacesState):Promise<void>{validLanguage(state.language);if(!validCoordinate(state.position)||!Number.isFinite(state.position.zoom)||state.position.zoom<0||state.position.zoom>20)throw new Error('Invalid map position');await this.storage.write(JSON.stringify(state));}
}
