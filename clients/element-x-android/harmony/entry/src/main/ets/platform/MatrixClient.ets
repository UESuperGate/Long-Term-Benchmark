import { LinkDeviceClient } from './LinkNewDevice';
import { ProtectedPin } from './ProtectedPin';
import { MediaCache } from './MediaCache';
import native from 'libmatrixclient.so';
import asset from '@ohos.security.asset';
import util from '@ohos.util';
import crypto from '@ohos.security.cryptoFramework';
import fs from '@ohos.file.fs';
import { BusinessError } from '@ohos.base';
export interface MatrixRoom { id:string; name:string; topic:string; encrypted:boolean; membership:number; readState?: MatrixRoomReadState | null; }
export interface MatrixRoomReadState { markedUnread: boolean; hasUnread: boolean; matchesUnreadFilter: boolean; hasMentions: boolean; }
export interface MatrixReaction {key:string;count:number;}
export interface MatrixMember {id:string;name:string;avatar:string;membership:number;power:number|null;powerInfinite?:boolean;role:number;roleName?:string;ignored:boolean;ambiguous:boolean;}
export interface MatrixUserProfile {id:string;name:string;avatar:string;}
export interface MatrixMembers {members:MatrixMember[];canKick:boolean;canBan:boolean;}
export interface MatrixReadReceipt {userId:string;timestamp:number;}
export interface MatrixEvent {id:string;eventId:string;sender:string;timestamp:number;own:boolean;message:boolean;msgtype:string;mediaSource:string;body:string;formattedBody:string;editable:boolean;canReply:boolean;edited:boolean;sendState:number;sendError:string;sendRetryable?:boolean;reactions:MatrixReaction[];readReceipts?:MatrixReadReceipt[];}
export interface MatrixEncryptionStatus {recoveryState:string;verificationState:string;backupState:string;ed25519Key:string;curve25519Key:string;isLastDevice:boolean;identityResetAvailable?:boolean;}
export interface MatrixIdentityReset {mode:'complete'|'password'|'browser';url?:string;}
export interface MatrixLoginMethods {password:boolean;oidc:boolean;}
export interface MatrixEventSource {model:string;originalJson:string;latestEditJson:string;}
export interface MatrixRedactionPermissions {own:boolean;other:boolean;}
export interface MatrixVerificationEmoji { symbol:string; description:string; }
export interface MatrixIncomingVerification { flowId:string; deviceId:string; }
export interface MatrixVerificationState {
  phase:string;
  initiator?:boolean;
  emojis?:MatrixVerificationEmoji[];
  decimals?:number[];
}
export interface MatrixVerificationSnapshot {
  incoming:MatrixIncomingVerification|null;
  verification:MatrixVerificationState;
}
export interface MatrixVerificationStatus { available:boolean; state?:MatrixVerificationSnapshot; }
export type MatrixVerificationAction = 'requestDeviceVerification'|'acceptDeviceVerification'|
  'declineIncomingVerification'|'startDeviceSas'|'approveDeviceSas'|'declineDeviceSas'|'cancelDeviceVerification';
export interface MatrixCallStatus {active:boolean;participants:string[];}
export interface MatrixNotificationRules {defaultEncryptedMode:string;roomMentionEnabled:boolean;inviteForMeEnabled:boolean;callEnabled:boolean;}
export type SlidingSyncPreference = 'unsupported'|'proxy'|'native';
enum MatrixLoginMode { Restore, VersionDefault, DiscoverProxy, DiscoverNative }
interface StoredSession {version:number;store:string;session:string;}

// Each handle owns the same complete SDK Client object used by Android 0.5.0.
export class MatrixClient implements LinkDeviceClient {
  private handle: number = 0;
  private alias: Uint8Array = new util.TextEncoder().encodeInto('elementx.matrix.session.v050');
  private store:string='';
  private storePath:string='';
  private persisted:boolean=false;
  async open(directory: string, server: string, simplifiedSync?: boolean): Promise<void> {
    await this.close();
    const digest = crypto.createMd('SHA256'); await digest.update({ data:new util.TextEncoder().encodeInto(server) });
    const hash = await digest.digest(); let key = ''; hash.data.forEach((value:number) => key += value.toString(16).padStart(2, '0'));
    this.alias = new util.TextEncoder().encodeInto('elementx.session.' + key);
    const saved=await this.storedBytes();const restoring=saved!==undefined;this.persisted=restoring;this.store=key;
    if(saved){
      try{const envelope=this.envelope(saved);if(envelope){if(!new RegExp('^'+key+'-[a-f0-9]{32}$').test(envelope.store))throw new Error('Invalid session storage binding');this.store=envelope.store;}}
      finally{saved.fill(0);}
    }else{const random=(await crypto.createRandom().generateRandom(16)).data;let suffix='';random.forEach((value:number)=>suffix+=value.toString(16).padStart(2,'0'));this.store=key+'-'+suffix;random.fill(0);}
    const databaseKey=await this.databaseKey(this.store,restoring);
    this.storePath=directory+'/matrix-encrypted-v050-'+this.store;
    let mode = MatrixLoginMode.VersionDefault;
    if (restoring) mode = MatrixLoginMode.Restore;
    else if (simplifiedSync === true) mode = MatrixLoginMode.DiscoverNative;
    else if (simplifiedSync === false) mode = MatrixLoginMode.DiscoverProxy;
    try { this.handle = await native.invoke('create', this.storePath, server, databaseKey, mode) as number; }
    finally { databaseKey.fill(0); }
  }
  private envelope(bytes:Uint8Array):StoredSession|undefined{
    if(bytes.length<5||bytes[0]!==76||bytes[1]!==84||bytes[2]!==66||bytes[3]!==49||bytes[4]!==58)return undefined;
    const value=JSON.parse(new util.TextDecoder().decodeWithStream(bytes.subarray(5))) as StoredSession;
    if(value.version!==1||!value.store||!value.session)throw new Error('Invalid stored Matrix session');return value;
  }
  private async storedBytes():Promise<Uint8Array|undefined>{
    const query:asset.AssetMap=new Map();query.set(asset.Tag.ALIAS,this.alias);query.set(asset.Tag.RETURN_TYPE,asset.ReturnType.ALL);
    try{const rows=await asset.query(query);return rows.length?rows[0].get(asset.Tag.SECRET) as Uint8Array:undefined;}catch(error){if((error as BusinessError).code===24000002)return undefined;throw error as Error;}
  }
  private async databaseKey(key:string,restoring:boolean): Promise<Uint8Array> {
    const alias=new util.TextEncoder().encodeInto('elementx.database.key.'+key), query:asset.AssetMap=new Map();
    query.set(asset.Tag.ALIAS,alias);query.set(asset.Tag.RETURN_TYPE,asset.ReturnType.ALL);
    try { const rows=await asset.query(query);if(rows.length)return rows[0].get(asset.Tag.SECRET) as Uint8Array; }
    catch(error){if((error as BusinessError).code!==24000002)throw error as Error;}
    if(restoring)throw new Error('The encrypted chat storage key is missing. Restore the device credentials before opening this session.');
    const bytes=(await crypto.createRandom().generateRandom(32)).data;
    const attrs:asset.AssetMap=new Map();attrs.set(asset.Tag.ALIAS,alias);attrs.set(asset.Tag.SECRET,bytes);attrs.set(asset.Tag.ACCESSIBILITY,asset.Accessibility.DEVICE_FIRST_UNLOCKED);
    try { await asset.add(attrs);return bytes; } catch(error){bytes.fill(0);throw error as Error;}
  }
  async sdkRecoveryStatus():Promise<string>{return await native.invoke('sdkRecoveryStatus',this.handle) as string;}
  async canLinkNewDevice():Promise<boolean>{return await native.invoke('canLinkNewDevice',this.handle) as boolean;}
  async startLinkMobile():Promise<string>{return await native.invoke('startLinkMobile',this.handle) as string;}
  async scanLinkDesktop(bytes:Uint8Array):Promise<string>{return await native.invoke('scanLinkDesktop',this.handle,bytes) as string;}
  async linkDeviceState(attempt:string):Promise<string>{return await native.invoke('linkDeviceState',this.handle,attempt) as string;}
  async cancelLinkDevice(attempt:string):Promise<void>{await native.invoke('cancelLinkDevice',this.handle,attempt);}
  async sendLinkCheckCode(attempt:string,code:string):Promise<void>{await native.invoke('sendLinkCheckCode',this.handle,attempt,code);}
  async confirmLinkAuthorization(attempt:string):Promise<void>{await native.invoke('confirmLinkAuthorization',this.handle,attempt);}
  async supportsPassword():Promise<boolean>{return await native.invoke('discovery',this.handle) as boolean;}
  async slidingSyncPreference():Promise<SlidingSyncPreference>{
    return await native.invoke('slidingSyncPreference',this.handle) as SlidingSyncPreference;
  }
  async loginMethods():Promise<MatrixLoginMethods>{
    try{return JSON.parse(await native.invoke('loginMethods',this.handle) as string) as MatrixLoginMethods;}
    catch(error){
      if((error as Error).message!=='Unknown Matrix operation')throw error as Error;
      return {password:await this.supportsPassword(),oidc:false};
    }
  }
  async startOidcLogin(directory:string):Promise<string>{
    if(this.persisted)throw new Error('Sign out before starting another session');
    return await native.invoke('startOidcLogin',this.handle,directory) as string;
  }
  async finishOidcLogin(redirect:string):Promise<void>{
    if(this.persisted)throw new Error('Sign out before starting another session');
    await this.persistSession(await native.invoke('finishOidcLogin',this.handle,redirect) as Uint8Array);
  }
  async cancelOidcLogin():Promise<void>{await native.invoke('cancelOidcLogin',this.handle);}
  async login(username: string, password: string): Promise<void> {
    if(this.persisted)throw new Error('Sign out before starting another session');
    await this.persistSession(await native.invoke('login', this.handle, username, password, 'Element X on HarmonyOS') as Uint8Array);
  }
  private async persistSession(bytes:Uint8Array):Promise<void>{
    const envelope:StoredSession={version:1,store:this.store,session:new util.Base64Helper().encodeToStringSync(bytes)};
    const stored=new util.TextEncoder().encodeInto('LTB1:'+JSON.stringify(envelope));
    const query: asset.AssetMap = new Map(); query.set(asset.Tag.ALIAS, this.alias);
    const update: asset.AssetMap = new Map(); update.set(asset.Tag.SECRET, stored);
    try {
      try { await asset.update(query, update); }
      catch (error) {
        if ((error as BusinessError).code !== 24000002) throw error as Error;
        const attrs: asset.AssetMap = new Map(); attrs.set(asset.Tag.ALIAS, this.alias); attrs.set(asset.Tag.SECRET, stored);
        attrs.set(asset.Tag.ACCESSIBILITY, asset.Accessibility.DEVICE_FIRST_UNLOCKED); await asset.add(attrs);
      }
      this.persisted=true;
    } catch(error) {
      // A server login is not usable until its local encrypted session is durable.
      // Revoke the new token and close the store if the credential service fails.
      try{await native.invoke('logout',this.handle);}catch(_logoutError){}
      try{await this.close();}catch(_closeError){}
      throw error as Error;
    } finally { bytes.fill(0);stored.fill(0); }
  }
  async restore(): Promise<boolean> {
    const query: asset.AssetMap = new Map(); query.set(asset.Tag.ALIAS, this.alias); query.set(asset.Tag.RETURN_TYPE, asset.ReturnType.ALL);
    let rows: asset.AssetMap[];
    try { rows = await asset.query(query); }
    catch (error) { if ((error as BusinessError).code === 24000002) return false; throw error as Error; }
    if (!rows.length) return false;
    const bytes = rows[0].get(asset.Tag.SECRET) as Uint8Array;
    let session:Uint8Array=bytes;
    try {const envelope=this.envelope(bytes);if(envelope){if(envelope.store!==this.store)throw new Error('Session storage changed');session=new util.Base64Helper().decodeSync(envelope.session);}await native.invoke('restore', this.handle, session); return true; } finally { bytes.fill(0);session.fill(0); }
  }
  async userId(): Promise<string> { return await native.invoke('userId', this.handle) as string; }
  async startSync(): Promise<void> { await native.invoke('startSync', this.handle); }
  async stopSync(): Promise<void> { await native.invoke('stopSync', this.handle); }
  async rooms(): Promise<MatrixRoom[]> { return JSON.parse(await native.invoke('rooms', this.handle) as string) as MatrixRoom[]; }
  sharePresencePreferencePath(): string { return this.storePath + '/public-read-receipts'; }
  async roomReadState(id: string): Promise<MatrixRoomReadState> {
    return JSON.parse(await native.invoke('roomReadState', this.handle, id) as string) as MatrixRoomReadState;
  }
  async setRoomUnread(id: string, unread: boolean): Promise<void> {
    await native.invoke('setRoomUnread', this.handle, id, unread ? 1 : 0);
  }
  async markRoomRead(id: string, publicReceipt: boolean): Promise<void> {
    await native.invoke('markRoomRead', this.handle, id, publicReceipt ? 1 : 0);
  }
  async timelineReadReceipt(id: string, eventId: string, publicReceipt: boolean): Promise<void> {
    await native.invoke('timelineReadReceipt', this.handle, id, eventId, publicReceipt ? 1 : 0);
  }
  async sendTypingNotice(roomId: string, typing: boolean): Promise<void> {
    await native.invoke('typingNotice', this.handle, roomId, typing ? 1 : 0);
  }
  async typingUsers(): Promise<string[]> {
    return JSON.parse(await native.invoke('typingUsers', this.handle) as string) as string[];
  }
  async createRoom(name:string,topic:string):Promise<string> {return await native.invoke('createRoom',this.handle,name.trim(),topic) as string;}
  async joinRoom(target:string):Promise<void> {await native.invoke('joinRoom',this.handle,target.trim());}
  async leaveRoom(id:string):Promise<void> {await native.invoke('leaveRoom',this.handle,id);}
  async roomName(id:string,name:string):Promise<void> {await native.invoke('roomName',this.handle,id,name.trim());}
  async roomTopic(id:string,topic:string):Promise<void> {await native.invoke('roomTopic',this.handle,id,topic);}
  async inviteRoom(id:string,user:string):Promise<void> {await native.invoke('inviteRoom',this.handle,id,user.trim());}
  async members(id:string):Promise<MatrixMembers>{return JSON.parse(await native.invoke('members',this.handle,id) as string) as MatrixMembers;}
  async userProfile(id:string):Promise<MatrixUserProfile>{return JSON.parse(await native.invoke('userProfile',this.handle,id) as string) as MatrixUserProfile;}
  async isUserBlocked(id:string):Promise<boolean>{return await native.invoke('isUserBlocked',this.handle,id) as boolean;}
  async setUserBlocked(id:string,blocked:boolean):Promise<void>{await native.invoke(blocked?'blockUser':'unblockUser',this.handle,id);}
  async startDirectRoom(id:string):Promise<string>{return await native.invoke('startDirectRoom',this.handle,id) as string;}
  async moderate(id:string,user:string,action:string,reason:string):Promise<void>{if(!['kickMember','banMember','unbanMember'].includes(action))throw new Error('Invalid member action');await native.invoke(action,this.handle,id,user,reason);}
  async openTimeline(id:string):Promise<void>{await native.invoke('openTimeline',this.handle,id);}
  async closeTimeline():Promise<void>{await native.invoke('closeTimeline',this.handle);}
  async timeline():Promise<MatrixEvent[]>{return JSON.parse(await native.invoke('timeline',this.handle) as string) as MatrixEvent[];}
  async paginate():Promise<boolean>{return await native.invoke('paginate',this.handle) as boolean;}
  async supportsPinnedMessages():Promise<boolean>{
    try{return await native.invoke('supportsPinnedMessages',this.handle) as boolean;}
    // This checks this adapter's pinned-UI availability, not server/SDK support.
    catch(error){const message=(error as Error).message;if(message==='Unknown Matrix operation'||message==='Operation is not yet migrated to the modern Matrix SDK: supportsPinnedMessages')return false;throw error as Error;}
  }
  async openPinnedTimeline():Promise<void>{await native.invoke('openPinnedTimeline',this.handle);}
  async pinnedTimeline():Promise<MatrixEvent[]>{return JSON.parse(await native.invoke('pinnedTimeline',this.handle) as string) as MatrixEvent[];}
  async canPinEvents():Promise<boolean>{return await native.invoke('canPinEvents',this.handle) as boolean;}
  async pinnedRedactionPermissions():Promise<MatrixRedactionPermissions>{return JSON.parse(await native.invoke('pinnedRedactionPermissions',this.handle) as string) as MatrixRedactionPermissions;}
  async pinnedEventSource(eventId:string):Promise<MatrixEventSource>{return JSON.parse(await native.invoke('pinnedEventSource',this.handle,eventId) as string) as MatrixEventSource;}
  async redactPinnedEvent(eventId:string):Promise<boolean>{return await native.invoke('redactPinnedEvent',this.handle,eventId) as boolean;}
  async forwardPinnedEvent(eventId:string,roomId:string):Promise<void>{await native.invoke('forwardPinnedEvent',this.handle,eventId,roomId);}
  async setPinned(eventId:string,pinned:boolean):Promise<boolean>{return await native.invoke(pinned?'pinEvent':'unpinEvent',this.handle,eventId) as boolean;}
  async focusTimelineEvent(eventId:string):Promise<void>{await native.invoke('focusTimelineEvent',this.handle,eventId);}
  async focusedTimeline():Promise<MatrixEvent[]>{return JSON.parse(await native.invoke('focusedTimeline',this.handle) as string) as MatrixEvent[];}
  async closeFocusedTimeline():Promise<void>{await native.invoke('closeFocusedTimeline',this.handle);}
  async paginateFocused():Promise<boolean>{return await native.invoke('paginateFocused',this.handle) as boolean;}
  async sendMessage(text:string):Promise<void>{await native.invoke('sendMessage',this.handle,text);}
  async sendHtml(body:string,htmlBody:string):Promise<void>{await native.invoke('sendHtml',this.handle,body,htmlBody);}
  async sendImage(path:string,mime:string,width:number,height:number,size:number,caption:string):Promise<void>{
    if(!path||path[0]!=='/')throw new Error('Choose an image file in app storage');
    if(!mime||width<1||height<1||size<1)throw new Error('Image metadata is incomplete');
    await native.invoke('sendImage',this.handle,path,mime,width,height,size,caption);
  }
  async sendFile(path:string,mime:string,size:number):Promise<void>{
    if(!path||path[0]!=='/')throw new Error('Choose a file in app storage');
    if(!mime||size<1)throw new Error('File metadata is incomplete');
    await native.invoke('sendFile',this.handle,path,mime,size);
  }
  async sendVoiceMessage(path:string,mime:string,durationSeconds:number,size:number):Promise<void>{
    if(!path||path[0]!=='/')throw new Error('Choose a voice file in app storage');
    if(!mime||durationSeconds<1||size<1)throw new Error('Voice metadata is incomplete');
    await native.invoke('sendVoiceMessage',this.handle,path,mime,durationSeconds,size);
  }
  async getMediaContent(source:string):Promise<Uint8Array>{
    if(!source.trim())throw new Error('Missing media source');
    return await native.invoke('getMediaContent',this.handle,source) as Uint8Array;
  }
  async getProfileAvatar(avatar:string,directory:string):Promise<string>{
    const digest=crypto.createMd('SHA256');
    await digest.update({data:new util.TextEncoder().encodeInto(this.store+'\n'+avatar)});
    const hash=await digest.digest();
    let filename='';
    hash.data.forEach((value:number)=>filename+=value.toString(16).padStart(2,'0'));
    const path=directory+'/'+filename;
    if(fs.accessSync(path)&&fs.statSync(path).size>0)return path;
    return await this.getMediaFile('',JSON.stringify({url:avatar}),'application/octet-stream',directory,filename);
  }
  async getMediaFile(itemId:string,sourceJson:string,mime:string,directory:string,body:string,eventId:string=''):Promise<string>{
    const key=(itemId&&itemId.trim())||(sourceJson&&sourceJson.trim());
    if(!key)throw new Error('Missing media source');
    if(!directory||directory[0]!=='/')throw new Error('Media cache directory required');
    if(eventId){return await MediaCache.resolve(directory,this.store,eventId,async(filename:string):Promise<string>=>{
      return await native.invoke('getMediaFile',this.handle,key,mime||'application/octet-stream',directory,filename) as string;
    });}
    return await native.invoke('getMediaFile',this.handle,key,mime||'application/octet-stream',directory,body||'') as string;
  }
  async replyMessage(id:string,text:string):Promise<void>{await native.invoke('replyMessage',this.handle,id,text);}
  async editMessage(id:string,text:string):Promise<void>{if(!await native.invoke('editMessage',this.handle,id,text))throw new Error('The message could not be edited');}
  async redactMessage(id:string):Promise<void>{if(!await native.invoke('redactMessage',this.handle,id))throw new Error('The message could not be removed');}
  async reactMessage(id:string,key:string):Promise<void>{await native.invoke('reactMessage',this.handle,id,key);}
  async retryMessages():Promise<void>{await native.invoke('retryMessages',this.handle);}
  async encryptionStatus():Promise<MatrixEncryptionStatus>{return JSON.parse(await native.invoke('encryptionStatus',this.handle) as string) as MatrixEncryptionStatus;}
  async startIdentityReset():Promise<MatrixIdentityReset>{return JSON.parse(await native.invoke('startIdentityReset',this.handle) as string) as MatrixIdentityReset;}
  async finishIdentityReset(password:string):Promise<void>{await native.invoke('finishIdentityReset',this.handle,password);}
  async cancelIdentityReset():Promise<boolean>{return await native.invoke('cancelIdentityReset',this.handle) as boolean;}
  async verificationStatus():Promise<MatrixVerificationStatus>{
    return JSON.parse(await native.invoke('verificationStatus',this.handle) as string) as MatrixVerificationStatus;
  }
  async deviceVerification(action:MatrixVerificationAction, flowId:string=''):Promise<void>{
    if(action==='acceptDeviceVerification'||action==='declineIncomingVerification'){
      if(!flowId)throw new Error('The incoming verification is no longer available');
      await native.invoke(action,this.handle,flowId);
    }else{
      await native.invoke(action,this.handle);
    }
  }
  async enableRecovery():Promise<string>{return await native.invoke('enableRecovery',this.handle) as string;}
  async recover(recoveryKey:string):Promise<void>{
    if(!recoveryKey.trim())throw new Error('Enter a recovery key');
    await native.invoke('recover',this.handle,recoveryKey.trim());
  }
  async setPusher(pushKey:string,appId:string,gatewayUrl:string,appDisplayName:string):Promise<void>{
    if(!pushKey.trim()||!appId.trim()||!gatewayUrl.trim())throw new Error('Push registration details are incomplete');
    await native.invoke('setPusher',this.handle,pushKey.trim(),appId.trim(),gatewayUrl.trim(),appDisplayName||'Element X Harmony');
  }
  async deletePusher(pushKey:string,appId:string):Promise<void>{
    if(!pushKey.trim()||!appId.trim())throw new Error('Push key and app id are required');
    await native.invoke('deletePusher',this.handle,pushKey.trim(),appId.trim());
  }
  async callStatus(roomId:string):Promise<MatrixCallStatus>{
    if(!roomId.trim())throw new Error('Room is required');
    return JSON.parse(await native.invoke('callStatus',this.handle,roomId.trim()) as string) as MatrixCallStatus;
  }
  async sendCallNotify(roomId:string):Promise<void>{
    if(!roomId.trim())throw new Error('Room is required');
    await native.invoke('sendCallNotify',this.handle,roomId.trim());
  }
  async deviceId():Promise<string>{return await native.invoke('deviceId',this.handle) as string;}
  async displayName():Promise<string>{return await native.invoke('displayName',this.handle) as string;}
  async setDisplayName(name:string):Promise<void>{
    if(!name.trim())throw new Error('Enter a display name');
    await native.invoke('setDisplayName',this.handle,name.trim());
  }
  async notificationRules():Promise<MatrixNotificationRules>{
    return JSON.parse(await native.invoke('notificationRules',this.handle) as string) as MatrixNotificationRules;
  }
  async setRoomMentionEnabled(enabled:boolean):Promise<void>{
    await native.invoke('setRoomMentionEnabled',this.handle,enabled?1:0);
  }
  async setInviteForMeEnabled(enabled:boolean):Promise<void>{
    await native.invoke('setInviteForMeEnabled',this.handle,enabled?1:0);
  }
  async setDefaultEncryptedNotificationMode(mode:number):Promise<void>{
    if(mode!==1&&mode!==2&&mode!==3)throw new Error('Invalid notification mode');
    await native.invoke('setDefaultEncryptedNotificationMode',this.handle,mode);
  }
  private async removeSavedSession():Promise<void>{
    const query: asset.AssetMap = new Map(); query.set(asset.Tag.ALIAS, this.alias);
    try { await asset.remove(query); } catch (error) { if ((error as BusinessError).code !== 24000002) throw error as Error; }
    this.persisted=false;
  }
  async canDeactivateAccount():Promise<boolean>{
    try{return await native.invoke('canDeactivateAccount',this.handle) as boolean;}
    catch(error){if((error as Error).message==='Unknown Matrix operation')return false;throw error as Error;}
  }
  private removeSessionFiles(path:string):void{
    if(!fs.lstatSync(path).isDirectory()){fs.unlinkSync(path);return;}
    for(const name of fs.listFileSync(path)){
      if(name!=='.'&&name!=='..')this.removeSessionFiles(path+'/'+name);
    }
    fs.rmdirSync(path);
  }
  async deactivateAccount(password:string,eraseData:boolean):Promise<boolean>{
    await native.invoke('deactivateAccount',this.handle,password,eraseData?1:0);
    // The server has already accepted deactivation. A local cleanup failure must not trigger another request.
    let cleaned=true;
    const path=this.storePath;
    const store=this.store;
    try{await this.removeSavedSession();}catch(_error){cleaned=false;this.persisted=false;}
    try{await this.close();}catch(_error){cleaned=false;}
    if(!this.handle&&/^[a-f0-9]{64}(-[a-f0-9]{32})?$/.test(store)&&path.endsWith('/matrix-encrypted-v050-'+store)){
      try{if(fs.accessSync(path))this.removeSessionFiles(path);}catch(_error){cleaned=false;}
    }
    return cleaned;
  }
  async logoutAfterPinLockout():Promise<void> {
    let localCleared=false;let remoteFailed=false;
    try { if(this.handle)await native.invoke('logout',this.handle); } catch(_) { remoteFailed=true; }
    try { await this.removeSavedSession();localCleared=true; } finally { await this.close(); }
    if(localCleared)await new ProtectedPin().clearAfterLogout();
    if(remoteFailed)throw new Error('Local session removed after PIN lockout; server revocation failed');
  }
  async logout(): Promise<string> {
    const logoutUrl = await native.invoke('logout', this.handle) as string;
    await this.removeSavedSession();await this.close();
    return logoutUrl;
  }
  async close(): Promise<void> {
    if(this.handle){await native.invoke('close',this.handle);this.handle=0;}
    if(this.store&&!this.persisted){const query:asset.AssetMap=new Map();query.set(asset.Tag.ALIAS,new util.TextEncoder().encodeInto('elementx.database.key.'+this.store));try{await asset.remove(query);}catch(error){if((error as BusinessError).code!==24000002)throw error as Error;}this.store='';}
    this.storePath='';
  }
}
