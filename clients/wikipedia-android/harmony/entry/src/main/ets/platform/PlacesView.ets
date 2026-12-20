import bundleManager from '@ohos.bundle.bundleManager';
import { BusinessError } from '@ohos.base';
import common from '@ohos.app.ability.common';
import webview from '@ohos.web.webview';
import { Runtime } from '../app/Runtime';
import { Article, Coordinate, ReadingList, htmlText, pageKey } from '../core/WikiModel';
import { MapPosition, MapViewport, PlacesState, PlacesPreferences, mapRadius, validCoordinate, shouldQueryMap, nearbyOrder, coordinateDistance } from '../core/Places';
import { NativeStateStorage } from './NativeStorage';
import { PlacesLocation } from './PlacesLocation';
import { placesMapOrigin, placesMapResource, placesMapUrl } from './PlacesMapResources';
interface PlacesMessage {type:string;value:boolean|string|number|MapViewport;}
interface MapConfiguration {language:string;dark:boolean;position:MapPosition;}
class PlacesBridge {receive:(value:string)=>void=(_value:string):void=>{};postMessage(value:string):void{if(value.length<=8192)this.receive(value);}}
@Component
export struct PlacesView {
 @Prop initialPage:Article|null=null;
 @Prop dark:boolean=false;
 @Prop tabCount:number=0;
 onTabs:()=>void=():void=>{};
 onSelect:(page:Article)=>void=(_page:Article):void=>{};
 onRead:(page:Article)=>void=(_page:Article):void=>{};
 onAction:(action:string,page:Article)=>void=(_action:string,_page:Article):void=>{};
 onClose:()=>void=():void=>{};
 @State private ready:boolean=false;
 @State private loaded:boolean=false;
 @State private error:string='';
 @State private busy:boolean=false;
 @State private language:string='en';
 @State private languages:string[]=[];
 @State private list:boolean=false;
 @State private query:string='';
 @State private searching:boolean=false;
 @State private submittedQuery:string='';
 private searchInput:TextInputController=new TextInputController();
 @State private menuPage:Article|null=null;
 private pendingDirections:Article|null=null;
 @State private menuOpen:boolean=false;
 @State private results:Article[]=[];
 @State private pages:Article[]=[];
 private markers:Article[]=[];
 private more:number|null=null;
 private context:common.UIAbilityContext=getContext(this) as common.UIAbilityContext;
 private preferences:PlacesPreferences=new PlacesPreferences(new NativeStateStorage(this.context.filesDir,'places.json'));
 private mapPosition:MapPosition={lat:0,lon:0,zoom:2};
 @State private viewport:MapViewport|null=null;
 private queried:MapViewport|null=null;
 private location:Coordinate|null=null;
 private locationWatch:PlacesLocation=new PlacesLocation();
 private controller:webview.WebviewController=new webview.WebviewController();
 private bridge:PlacesBridge=new PlacesBridge();
 private active:boolean=true;
 private version:number=0;
 private searchVersion:number=0;
 private write:Promise<void>=Promise.resolve();
 private initialLoad:boolean=true;
 aboutToAppear():void{this.active=true;this.bridge.receive=(value:string)=>this.message(value);this.start();}
 aboutToDisappear():void{this.active=false;this.locationWatch.stop();this.version++;this.searchVersion++;this.bridge.receive=(_value:string):void=>{};this.persist();}
 private async start():Promise<void>{
  const settings=Runtime.library.snapshot().settings,state=await this.preferences.load(settings.language);this.languages=settings.appLanguages||[settings.language];this.language=this.languages.includes(state.language)?state.language:this.languages[0];this.mapPosition=state.position;this.list=state.list;
  const coordinate=this.initialPage?.coordinates?.find(validCoordinate);
  if(coordinate&&this.initialPage){this.language=this.initialPage.language;this.mapPosition={lat:coordinate.lat,lon:coordinate.lon,zoom:15.9};this.list=false;}
  this.ready=true;
 }
 private persist():void{const state:PlacesState={language:this.language,position:this.mapPosition,list:this.list};this.write=this.write.catch(()=>{}).then(()=>this.preferences.save(state)).catch((error:Error)=>{if(this.active)this.error=error.message;});}
 private async script(code:string):Promise<void>{if(this.active)await this.controller.runJavaScript(code).catch((error:Error)=>{if(this.active)this.error=error.message;});}
 private message(value:string):void{
  if(!this.active)return;
  try{
   const message=JSON.parse(value) as PlacesMessage;
   if(message.type==='ready'){const config:MapConfiguration={language:this.language,dark:this.dark,position:this.mapPosition};this.script('window.WikipediaPlaces.init('+JSON.stringify(config)+')');}
   else if(message.type==='loaded'){this.loaded=true;}
   else if(message.type==='viewport'){
    const next=message.value as MapViewport;if(!validCoordinate(next)||!Number.isFinite(next.zoom)||!Number.isFinite(next.latitudeSpan)||!Number.isFinite(next.longitudeSpan))return;
    this.viewport=next;this.mapPosition={lat:next.lat,lon:next.lon,zoom:next.zoom};this.persist();if(shouldQueryMap(this.queried,next))this.fetchNearby(next);
   }else if(message.type==='select'&&typeof message.value==='number'){const page=this.markers.find((page)=>page.pageId===message.value);if(page)this.onSelect(page);}
   else if(message.type==='error'&&typeof message.value==='string'){this.error=message.value;}
  }catch(error){this.error=(error as Error).message;}
 }
 private async fetchNearby(viewport:MapViewport):Promise<void>{
  const version=++this.version,language=this.language;this.busy=true;this.error='';
  try{const pages=await Runtime.api.nearby(language,viewport.lat,viewport.lon,mapRadius(viewport.latitudeSpan));if(!this.active||version!==this.version)return;this.queried=viewport;
   const incoming=nearbyOrder(pages,this.location),seen=incoming.map((page)=>page.pageId);this.pages=incoming;this.markers=incoming.concat(this.markers.filter((page)=>!seen.includes(page.pageId))).slice(0,250);
   await this.script('window.WikipediaPlaces.pages('+JSON.stringify(incoming)+','+JSON.stringify(language)+','+(Runtime.library.snapshot().settings.loadImages!==false)+')');
  }catch(error){if(this.active&&version===this.version)this.error=(error as Error).message;}finally{if(this.active&&version===this.version)this.busy=false;}
 }
 private async search(more:boolean=false):Promise<void>{
  this.searchInput.stopEditing();const query=this.query.trim(),version=++this.searchVersion;this.searching=!!query;if(!this.searching){this.results=[];return;}this.submittedQuery=query;this.busy=true;this.error='';
  try{const result=await Runtime.search(query,this.language,more?this.more:null,true);if(!this.active||version!==this.searchVersion)return;this.results=more?this.results.concat(result.pages):result.pages;this.more=result.continuation;}
  catch(error){if(this.active&&version===this.searchVersion)this.error=(error as Error).message;}finally{if(this.active&&version===this.searchVersion)this.busy=false;}
 }
 private async focus(page:Article):Promise<void>{
  const point=page.coordinates?.find(validCoordinate);if(!point){this.error='This article has no Earth coordinates.';return;}
  this.query='';this.searching=false;this.results=[];this.list=false;this.mapPosition={lat:point.lat,lon:point.lon,zoom:15.9};this.persist();await this.script('window.WikipediaPlaces.center('+JSON.stringify(this.mapPosition)+','+JSON.stringify(page.title)+')');if(this.active)this.onSelect(page);
 }
 private async locate():Promise<void>{
  this.busy=true;this.error='';try{const point=await PlacesLocation.current(this.context);if(!this.active)return;this.location=point;this.list=false;this.mapPosition={lat:point.lat,lon:point.lon,zoom:15};await this.script('window.WikipediaPlaces.locate('+JSON.stringify(point)+');window.WikipediaPlaces.center('+JSON.stringify(this.mapPosition)+',"")');this.pages=nearbyOrder(this.pages,point);this.persist();this.locationWatch.start((next:Coordinate)=>{if(this.active){this.location=next;this.pages=nearbyOrder(this.pages,next);this.script('window.WikipediaPlaces.locate('+JSON.stringify(next)+')');}},(message:string)=>{if(this.active)this.error=message;},(degrees:number)=>{if(this.active)this.script('window.WikipediaPlaces.heading('+degrees+')');});}catch(error){if(this.active)this.error=(error as Error).message;}finally{if(this.active)this.busy=false;}
 }
 private changeLanguage(index:number):void{this.language=this.languages[index];this.version++;this.searchVersion++;this.pages=[];this.markers=[];this.queried=null;this.persist();if(this.searching)this.search();if(this.viewport)this.fetchNearby(this.viewport);}
 private distance(page:Article):string{if(!this.location||!page.coordinates?.length)return '';const distance=coordinateDistance(this.location,page.coordinates[0]);return distance<1000?Math.round(distance)+' m':(distance/1000).toFixed(1)+' km';}
 private saved(page:Article):boolean{return Runtime.library.snapshot().saved.some((entry)=>pageKey(entry.page)===pageKey(page));}
 private memberships(page:Article):ReadingList[]{const state=Runtime.library.snapshot(),ids=state.saved.filter((entry)=>pageKey(entry.page)===pageKey(page)).map((entry)=>entry.listId);return Runtime.library.lists().filter((list)=>ids.includes(list.id));}
 private async directions(page:Article):Promise<void>{
  const point=page.coordinates?.find(validCoordinate);if(!point)return;
  try{const uri='geo:0,0?q='+point.lat+','+point.lon+'('+encodeURIComponent(page.title)+')';
   if(!bundleManager.canOpenLink(uri)){console.info('Wikipedia Places: no directions handler');this.getUIContext().getPromptAction().showToast({message:'No installed map app can open directions.',duration:3000});return;}
   await this.context.startAbility({action:'ohos.want.action.viewData',uri});}catch(error){const code=(error as BusinessError).code;console.info('Wikipedia Places: directions failed '+code);this.getUIContext().getPromptAction().showToast({message:code===16000001||code===16000019?'No installed map app can open directions.':'Could not open directions: '+(error as Error).message,duration:3000});}
 }
 @Builder private placeMenu(page:Article){
  Menu(){
   if(this.saved(page)){
    MenuItem({content:'Save to another list'}).id('places-save-list').onClick(()=>{this.menuOpen=false;this.onAction('list',page);})
    if(this.memberships(page).length===1){MenuItem({content:'Move from '+this.memberships(page)[0].title+' to another list'}).id('places-move-list').onClick(()=>{this.menuOpen=false;this.onAction('move',page);})}
    MenuItem({content:this.memberships(page).length===1?'Remove from '+this.memberships(page)[0].title:'Remove from saved lists'}).id('places-remove').onClick(()=>{this.menuOpen=false;this.onAction('remove',page);})
   }
   else{MenuItem({content:'Save'}).id('places-save-default').onClick(()=>{this.menuOpen=false;this.onAction('save',page);})}
   MenuItem({content:'Share'}).id('places-share').onClick(()=>{this.menuOpen=false;this.onAction('share',page);})
   MenuItem({content:'Open in new tab'}).id('places-new-tab').onClick(()=>{this.menuOpen=false;this.onAction('tab',page);})
   MenuItem({content:'Copy link address'}).id('places-copy').onClick(()=>{this.menuOpen=false;this.onAction('copy',page);})
   MenuItem({content:'Get directions'}).id('places-directions').onClick(()=>{this.pendingDirections=page;this.menuOpen=false;})
  }
 }
 @Builder private activeMenu(){if(this.menuPage){this.placeMenu(this.menuPage)}}
 @Builder private pageList(){
  Scroll(){Column({space:8}){
   if(!(this.searching?this.results:this.pages).length&&!this.busy){Text(this.searching?'No places found. Try another search.':'No articles here. Move the map or search a place.').id('places-empty')}
   ForEach(this.searching?this.results:this.pages,(page:Article)=>{Button(){Row({space:8}){Column(){Text(htmlText(page.displayTitle||page.title)).fontSize(17).maxLines(2);Text(page.description).fontSize(12).maxLines(1);if(this.distance(page)){Text(this.distance(page)).fontSize(11)}}.layoutWeight(1).alignItems(HorizontalAlign.Start);if(page.thumbnail&&Runtime.library.snapshot().settings.loadImages!==false){Image(page.thumbnail).width(50).height(50).objectFit(ImageFit.Cover)}}.width('100%')}.id((this.searching?'places-search-':'places-page-')+page.pageId).type(ButtonType.Normal).height(88).width('100%').gesture(GestureGroup(GestureMode.Exclusive,LongPressGesture({duration:500}).onAction(()=>{console.info('Wikipedia Places: context menu requested');this.menuPage=page;this.menuOpen=true;}),TapGesture().onAction(()=>{if(this.searching)this.focus(page);else this.onRead(page);})))},(page:Article)=>page.language+':'+page.pageId)
   if(this.searching&&this.more!==null&&this.results.length){Button('More places').id('places-search-more').onClick(()=>this.search(true))}
  }.width('100%').padding(10)}.height('100%').width('100%')
 }
 build(){
  Column({space:4}){
   Row(){Button('Back').id('places-back').onClick(()=>this.onClose());Text('Places').fontSize(20).layoutWeight(1);if(this.tabCount>0){Button('Tabs '+this.tabCount).id('places-tabs').onClick(()=>this.onTabs())}Select(this.languages.map((code:string):SelectOption=>({value:code}))).id('places-language').value(this.language).selected(Math.max(0,this.languages.indexOf(this.language))).onSelect((index:number)=>this.changeLanguage(index));}
   Row(){TextInput({text:this.query,placeholder:'Search places',controller:this.searchInput}).id('places-search-input').layoutWeight(1).onChange((value:string)=>this.query=value).onSubmit(()=>this.search());Button('Search').id('places-search-submit').onClick(()=>this.search());if(this.searching){Button('Clear').id('places-search-clear').onClick(()=>{this.query='';this.searching=false;this.searchVersion++;this.busy=false;});}}
   Row(){Button('Map').id('places-map-mode').onClick(()=>{this.list=false;this.searching=false;this.persist();this.script('window.WikipediaPlaces.resize()');});Button('List').id('places-list-mode').onClick(()=>{this.list=true;this.searching=false;this.persist();});Button('My location').id('places-location').onClick(()=>this.locate());Button('Refresh').id('places-refresh').enabled(this.viewport!==null).onClick(()=>{if(this.viewport)this.fetchNearby(this.viewport);});}
   if(this.busy){Progress({value:30,total:100,type:ProgressType.Linear})}
   if(this.error){Text(this.error).id('places-error').fontSize(12).fontColor('#b32424').maxLines(3)}
   Text(this.loaded?'Map ready · '+this.pages.length+' places':'Loading map…').id('places-status').fontSize(11)
   if(this.searching){Text(this.results.length+' results for “'+this.submittedQuery+'”').id('places-search-count').fontSize(12)}
   Stack(){
    if(this.ready){Web({src:placesMapUrl,controller:this.controller}).id('places-map-web').javaScriptAccess(true).domStorageAccess(false).fileAccess(false).onlineImageAccess(true)
     .onControllerAttached(()=>{this.controller.setCustomUserAgent(this.controller.getUserAgent()+' LongTermBenchmarkMigration/1.0 (Wikipedia HarmonyOS client)');})
     .javaScriptProxy({object:this.bridge,name:'WikipediaPlacesBridge',methodList:['postMessage'],controller:this.controller})
     .onInterceptRequest((event) => { if (event && event.request.getRequestUrl().startsWith(placesMapOrigin)) return placesMapResource(this.context, event.request.getRequestUrl()); return null; })
     .onLoadIntercept((event)=>{if(!event)return true;const url=event.data.getRequestUrl();if(this.initialLoad&&url===placesMapUrl){this.initialLoad=false;return false;}if(/^https:\/\/(www\.)?(wikimedia\.org|openstreetmap\.org|openfreemap\.org|openmaptiles\.org|maplibre\.org)\//.test(url))Runtime.external(url);return url!=='about:blank';})
     .onErrorReceive((event)=>{if(event?.request.isMainFrame())this.error=event.error.getErrorInfo();}).visibility(this.list||this.searching?Visibility.Hidden:Visibility.Visible).width('100%').height('100%')}
    if(this.searching||this.list){this.pageList()}
   }.layoutWeight(1).width('100%')
  }.width('100%').height('100%').bindContextMenu(this.menuOpen,this.activeMenu,{onDisappear:()=>{this.menuOpen=false;const page=this.pendingDirections;this.pendingDirections=null;if(page)setTimeout(()=>{if(this.active)this.directions(page);},0);}})
 }
}
