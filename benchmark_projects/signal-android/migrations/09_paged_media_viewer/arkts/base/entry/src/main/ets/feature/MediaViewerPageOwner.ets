export type JsonMap = Record<string, Object>;
export function jsonMap(keys:string[]=[],values:Object[]=[]):JsonMap{const value=JSON.parse('{}') as JsonMap;for(let i=0;i<keys.length;i++)value[keys[i]]=values[i];return value;}
function clone(value:JsonMap):JsonMap{return JSON.parse(JSON.stringify(value)) as JsonMap;}
/** v8.31.2 legacy single-item media preview. */
export class MediaViewerPageOwner{
  private state:JsonMap=jsonMap();private effects:JsonMap[]=[];private actions:JsonMap[]=[];private calls:string[]=[];
  static create(input:JsonMap):MediaViewerPageOwner{const owner=new MediaViewerPageOwner();owner.mount(input);return owner;}
  mount(input:JsonMap):void{this.state=jsonMap(['legacySingleItemPreview','finished','items'],[true,false,[]]);const initial=this.map(input['initialItem']);if(Object.keys(initial).length>0)this.state['currentAttachmentId']=this.num(initial,'id');this.effects=[];this.actions=[];this.calls=['MediaViewerPageOwner.mount'];}
  dispatch(event:JsonMap):void{const name=this.text(event,'name');this.calls.push(`MediaViewerPageOwner.dispatch:${name}`);this.state['unsupportedPagedEvent']=name;}
  checkpoint():JsonMap{return jsonMap();}
  currentSnapshot():JsonMap{return jsonMap(['state','effects','actions','productionCalls'],[clone(this.state),JSON.parse(JSON.stringify(this.effects)) as Object,JSON.parse(JSON.stringify(this.actions)) as Object,[...this.calls]]);}
  private map(value:Object|undefined):JsonMap{return value!==undefined&&value!==null&&!Array.isArray(value)?value as JsonMap:jsonMap();}private text(value:JsonMap,key:string):string{const item=value[key];return typeof item==='string'?item:'';}private num(value:JsonMap,key:string):number{const item=value[key];return typeof item==='number'?item:0;}
}
