import common from '@ohos.app.ability.common';
import asset from '@ohos.security.asset';
import crypto from '@ohos.security.cryptoFramework';
import util from '@ohos.util';
import http from '@ohos.net.http';
import { BusinessError } from '@ohos.base';
import { DeviceQrCode } from '../platform/DeviceQrCode';
import native from 'libmatrixclient.so';

interface PeerProgress {step:string;checkCode:string;error:string;}
interface LinkParseFailure {errorType:string;errorVariant:number;}
interface PeerRoom {id:string;encrypted:boolean;}
// External actor only. The subject application keeps its own unchanged SDK
// owner flow, system/application authentication and confirmation controls.
@Entry @Component struct Index {
 @State imageUrl:string='';
 @State status:string='Ready';
 @State progress:string='{}';
 @State identity:string='';
 @State recovery:string='';
 @State invalidQrResult:string='Not tested';
 @State roomId:string='';
 @State eventId:string='';
 @State message:string='';
 @State roomStatus:string='Ready';
 @State roomResult:string='';
 private handle:number=0;
 private attempt:string='';
 private polling:number=-1;
 private refreshing:boolean=false;
 private completed:boolean=false;
 private alias(name:string):Uint8Array{return new util.TextEncoder().encodeInto('elementx.external-peer.'+name);}
 private async read(name:string):Promise<Uint8Array|undefined>{
  const query:asset.AssetMap=new Map();query.set(asset.Tag.ALIAS,this.alias(name));query.set(asset.Tag.RETURN_TYPE,asset.ReturnType.ALL);
  try{const rows=await asset.query(query);return rows.length?rows[0].get(asset.Tag.SECRET) as Uint8Array:undefined;}
  catch(error){if((error as BusinessError).code===24000002)return undefined;throw error as Error;}
 }
 private async save(name:string,bytes:Uint8Array):Promise<void>{
  const query:asset.AssetMap=new Map();query.set(asset.Tag.ALIAS,this.alias(name));
  const update:asset.AssetMap=new Map();update.set(asset.Tag.SECRET,bytes);
  try{await asset.update(query,update);}catch(error){if((error as BusinessError).code!==24000002)throw error as Error;query.set(asset.Tag.SECRET,bytes);query.set(asset.Tag.ACCESSIBILITY,asset.Accessibility.DEVICE_FIRST_UNLOCKED);await asset.add(query);}
 }
 private async initialize():Promise<void>{
  if(this.handle){await native.invoke('close',this.handle);this.handle=0;}
  let key=await this.read('database-key');if(!key){key=(await crypto.createRandom().generateRandom(32)).data;await this.save('database-key',key);}
  try{this.handle=await native.invoke('create',(getContext(this) as common.UIAbilityContext).filesDir+'/peer-sdk','http://127.0.0.1:18886',key,1) as number;}finally{key.fill(0);}
 }
 private async scan():Promise<void>{
  const url=this.imageUrl;this.imageUrl='';
  if(!/^http:\/\/127\.0\.0\.1:18889\/[a-f0-9]{64}\.png$/.test(url)){this.status='FAIL invalid private transport URL';return;}
  const request=http.createHttp();this.status='Reading external QR image';
  try{
   await this.initialize();
   const response=await request.request(url,{method:http.RequestMethod.GET,expectDataType:http.HttpDataType.ARRAY_BUFFER,readTimeout:10000,connectTimeout:10000});
   if(response.responseCode!==200)throw new Error('QR transport rejected image request');
   const encoded=new Uint8Array(response.result as ArrayBuffer);
   try{const bytes=await DeviceQrCode.decodeImage(encoded);try{this.attempt=await native.invoke('scanLoginQr',this.handle,bytes) as string;}finally{bytes.fill(0);}}finally{encoded.fill(0);}
   this.status='Actual SDK peer pairing';
  }catch(error){this.status='FAIL '+String(error);}finally{request.destroy();}
 }
 private async identify():Promise<void>{
  const kind=await native.invoke('sessionAuthKind',this.handle) as string;
  if(kind!=='oauth')throw new Error('Peer SDK session is not OAuth');
  this.identity=(await native.invoke('userId',this.handle) as string)+' '+(await native.invoke('deviceId',this.handle) as string);
  this.recovery=await native.invoke('sdkRecoveryStatus',this.handle) as string;
 }
 private async refresh():Promise<void>{
  if(this.refreshing||!this.attempt||this.completed)return;this.refreshing=true;
  try{this.progress=await native.invoke('linkDeviceState',this.handle,this.attempt) as string;const state=JSON.parse(this.progress) as PeerProgress;
   if(state.step==='error')throw new Error(state.error);
   if(state.step==='done'){await this.identify();const session=await native.invoke('exportSession',this.handle) as Uint8Array;try{await this.save('session',session);}finally{session.fill(0);}this.completed=true;this.status='PASS actual SDK peer paired';}
  }catch(error){this.status='FAIL '+String(error);}finally{this.refreshing=false;}
 }
 private async restore():Promise<void>{
  try{const session=await this.read('session');if(!session)throw new Error('No protected peer session');try{await this.initialize();await native.invoke('restore',this.handle,session);}finally{session.fill(0);}await this.identify();this.status='PASS actual SDK peer restored';}
  catch(error){this.status='FAIL '+String(error);}
 }
 private async rejectInvalidQr():Promise<void>{
  this.invalidQrResult='Testing actual SDK parser';
  try{
   if(!this.handle)throw new Error('Restore a real peer session first');
   const kind=await native.invoke('sessionAuthKind',this.handle) as string;if(kind!=='oauth')throw new Error('A real OAuth peer session is required');
   const vectors:Uint8Array[]=[new Uint8Array([0]),new util.TextEncoder().encodeInto('not a Matrix QR code'),new Uint8Array([77,65,84,82,73,88,255,0,1])];
   let checked:number=0;
   for(const bytes of vectors){
    let attempt:string='';
    try{
     attempt=await native.invoke('scanLinkDesktop',this.handle,bytes) as string;
     const state=await native.invoke('linkDeviceState',this.handle,attempt) as string;
     const progress=JSON.parse(state) as PeerProgress;
     const error=JSON.parse(state) as LinkParseFailure;
     if(progress.step!=='scan_failed'||error.errorType!=='QrCodeDecodeError'||error.errorVariant!==1)throw new Error('Actual SDK parser did not report its pinned decode error family');
     checked++;
    }finally{bytes.fill(0);if(attempt)await native.invoke('cancelLinkDevice',this.handle,attempt);}
   }
   if(checked!==3)throw new Error('Incomplete SDK rejection checks');this.invalidQrResult='PASS actual SDK rejected 3 invalid inputs';
  }catch(error){this.invalidQrResult='FAIL '+String(error);}
 }
 private async syncRoom():Promise<void>{
  try{
   if(!this.handle||!this.roomId.startsWith('!'))throw new Error('Restore peer and enter a real room');
   await native.invoke('startSync',this.handle);this.roomStatus='Waiting for actual SDK room';
   for(let attempt:number=0;attempt<80;attempt++){
    const rooms=JSON.parse(await native.invoke('rooms',this.handle) as string) as PeerRoom[];
    if(rooms.some((room:PeerRoom)=>room.id===this.roomId&&room.encrypted)){
     await native.invoke('openTimeline',this.handle,this.roomId);this.roomStatus='PASS actual SDK encrypted room synchronized';return;
    }
    await new Promise<void>((resolve:()=>void)=>{setTimeout(resolve,500);});
   }
   throw new Error('Actual SDK encrypted room unavailable');
  }catch(error){this.roomStatus='FAIL '+String(error);}
 }
 private async fetchRoomEvent():Promise<void>{
  try{this.roomResult=await native.invoke('fetchText',this.handle,this.roomId,this.eventId) as string;this.roomStatus='PASS actual SDK event decrypted';}
  catch(error){this.roomStatus='FAIL '+String(error);}
 }
 private async sendRoomMessage():Promise<void>{
  try{await native.invoke('sendMessage',this.handle,this.message);this.message='';this.roomStatus='PASS actual SDK message queued';}
  catch(error){this.roomStatus='FAIL '+String(error);}
 }
 aboutToAppear():void{this.polling=setInterval(()=>this.refresh(),250);}
 aboutToDisappear():void{if(this.polling!==-1)clearInterval(this.polling);}
 build(){Scroll(){Column({space:12}){
  Text('External SDK peer').fontSize(24)
  TextInput({text:this.imageUrl,placeholder:'Private image transport URL'}).id('peer-image-url').onChange((value:string)=>this.imageUrl=value)
  Button('Scan actual image').id('peer-scan').onClick(()=>this.scan())
  Button('Restore protected SDK session').id('peer-restore').onClick(()=>this.restore())
  Text(this.status).id('peer-status')
  Text(this.progress).id('peer-progress')
  Text(this.identity).id('peer-identity')
  Text(this.recovery).id('peer-recovery')
  Button('Test actual SDK invalid inputs').id('peer-invalid-qr').onClick(()=>this.rejectInvalidQr())
  Text(this.invalidQrResult).id('peer-invalid-result')
  TextInput({text:this.roomId,placeholder:'Actual encrypted room ID'}).id('peer-room-id').onChange((value:string)=>this.roomId=value)
  Button('Synchronize actual encrypted room').id('peer-room-sync').onClick(()=>this.syncRoom())
  TextInput({text:this.eventId,placeholder:'Actual encrypted event ID'}).id('peer-event-id').onChange((value:string)=>this.eventId=value)
  Button('Decrypt actual event').id('peer-event-fetch').onClick(()=>this.fetchRoomEvent())
  TextInput({text:this.message,placeholder:'Reply through actual SDK'}).id('peer-message').onChange((value:string)=>this.message=value)
  Button('Send actual encrypted reply').id('peer-message-send').onClick(()=>this.sendRoomMessage())
  Text(this.roomStatus).id('peer-room-status')
  Text(this.roomResult).id('peer-room-result')
 }.padding(20).width('100%')}.width('100%').height('100%')}
}
