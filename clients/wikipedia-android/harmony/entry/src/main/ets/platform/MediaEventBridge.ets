export class MediaEventBridge {
  receive:(value:string)=>void=()=>{};
  postMessage(value:string):void{if(value.length<=2048)this.receive(value);}
}
