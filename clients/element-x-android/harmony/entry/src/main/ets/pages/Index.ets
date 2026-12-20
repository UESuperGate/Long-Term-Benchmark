import { isPermittedHomeserver, isLoopbackBrowserAddress } from '../platform/HomeserverAddress';
import common from '@ohos.app.ability.common';
import fs from '@ohos.file.fs';
import { MediaSelection } from '../platform/MediaSelection';
import inputMethod from '@ohos.inputMethod';
import pasteboard from '@ohos.pasteboard';
import url from '@ohos.url';
import { KeyboardAvoidMode } from '@ohos.arkui.UIContext';
import { MatrixClient, MatrixRoom, MatrixEvent, MatrixReaction, MatrixMember, MatrixEncryptionStatus, MatrixNotificationRules, MatrixRoomReadState, MatrixReadReceipt, MatrixUserProfile } from '../platform/MatrixClient';
import { MatrixVerificationSnapshot, MatrixVerificationAction, MatrixVerificationEmoji, MatrixEventSource } from '../platform/MatrixClient';
import { OidcRedirect } from '../platform/OidcRedirect';
import { defaultElementAppConfig, ElementFeatureFlags } from '../core/ElementCoreAndConfig';
import { ElementUserPreferences, defaultElementPreferences, planCacheClean } from '../core/ElementCryptoAndStorage';
import { runNotificationTroubleshooter } from '../core/ElementAuthAndSecurity';
import { formatRelativeTimestamp } from '../core/ElementDesignAndUtils';
import { validateCreateRoomInput } from '../core/ElementRoomsAndDirectory';
import { validatePollDraft } from '../core/ElementMessagingAndMedia';
import {
  ElementBenchActionResult,
  runExGalleryMessagesBench,
  runExJoinRoomByAddressBench,
  runExLiveLocationBench,
  runExMediaUploadQualityBench,
  runExMultiSelectPollsBench,
  runExRecentSearchBench,
  runExReportRoomBench,
  runExRoomUpgradeNavBench,
  runExSpacesLifecycleBench,
  runExThreadsBench,
  runExTimelineProtectionBench,
  runExUserStatusBench,
  runExUserVerificationBench,
} from '../core/ElementBenchServices';

@Observed
class TimelineMessage implements MatrixEvent {
  id:string='';eventId:string='';sender:string='';timestamp:number=0;own:boolean=false;message:boolean=false;msgtype:string='text';mediaSource:string='';body:string='';formattedBody:string='';editable:boolean=false;canReply:boolean=false;edited:boolean=false;sendState:number=0;sendError:string='';sendRetryable:boolean=false;reactions:MatrixReaction[]=[];localPath:string='';mediaBytes:number=0;mediaError:string='';
  readReceipts:MatrixReadReceipt[]=[];
  receiptText:string='';
  constructor(event:MatrixEvent){this.update(event);}
  update(event:MatrixEvent):void {
    const sourceChanged=this.mediaSource!==event.mediaSource;
    this.id=event.id;this.eventId=event.eventId;this.sender=event.sender;this.timestamp=event.timestamp;this.own=event.own;this.message=event.message;this.msgtype=event.msgtype||'text';this.mediaSource=event.mediaSource||'';this.body=event.body;this.formattedBody=event.formattedBody||'';this.editable=event.editable;this.canReply=event.canReply;this.edited=event.edited;this.sendState=event.sendState;this.sendError=event.sendError;this.sendRetryable=event.sendRetryable??(event.sendState===2);this.reactions=event.reactions;
    this.readReceipts=event.readReceipts||[];
    if(sourceChanged){this.localPath='';this.mediaBytes=0;this.mediaError='';}
  }
}
@Component
struct TimelineRow {
  @ObjectLink event:TimelineMessage;
  @Prop busy:boolean=false;
  @Prop pinnedRow:boolean=false;
  @Prop focused:boolean=false;
  @Prop showReceipts:boolean=false;
  onActions:(event:MatrixEvent)=>void=(_event:MatrixEvent):void=>{};
  onReaction:(id:string,key:string)=>void=(_id:string,_key:string):void=>{};
  onOpenMedia:(event:TimelineMessage)=>void=(_event:TimelineMessage):void=>{};
  onOpenReceipts:(event:TimelineMessage)=>void=(_event:TimelineMessage):void=>{};
  onOpenSender:(id:string)=>void=(_id:string):void=>{};
  build(){
    Column({space:5}){
      if(!this.pinnedRow&&this.event.sender){
        Text(this.event.sender).id('message-sender-'+this.event.id).fontSize(12).fontColor('#555555')
          .onClick(()=>this.onOpenSender(this.event.sender))
      }else{Text(this.event.sender).fontSize(12).fontColor('#555555')}
      Text(this.event.body||(this.pinnedRow?'Message unavailable':'')).id((this.pinnedRow?'pinned-body-':'message-body-')+this.event.id).fontSize(17).copyOption(CopyOptions.LocalDevice)
      if(this.event.formattedBody){
        Text('Formatted HTML').id('message-formatted-label-'+this.event.id).fontSize(12)
        // Show decrypted org.matrix.custom.html payload (RichText/Web expands and hides siblings).
        Text(this.event.formattedBody).id('message-formatted-'+this.event.id).fontSize(14).fontColor('#1a1a1a').copyOption(CopyOptions.LocalDevice)
      }
      if(this.event.msgtype==='image'){
        Text('Encrypted image').id('message-media-'+this.event.id).fontSize(12)
        if(this.event.mediaError){Text(this.event.mediaError).id('message-media-error-'+this.event.id).fontSize(12).fontColor('#b3261e')}
        if(this.event.localPath){
          Text('Downloaded '+this.event.mediaBytes+' bytes').id('message-media-ready-'+this.event.id).fontSize(12)
          // Harmony Image requires a file:// URI for app-private paths (same as Wikipedia NativeStorage).
          Image(this.event.localPath.startsWith('file://')?this.event.localPath:('file://'+this.event.localPath)).id('message-image-'+this.event.id).width('100%').height(160).objectFit(ImageFit.Contain)
        } else {Button('Show image').id('message-open-media-'+this.event.id).enabled(!this.busy&&(!!this.event.mediaSource||!!this.event.id)).onClick(()=>this.onOpenMedia(this.event))}
      }
      if(this.event.msgtype==='file'){
        Text('Encrypted file').id('message-media-'+this.event.id).fontSize(12)
        if(this.event.mediaError){Text(this.event.mediaError).id('message-media-error-'+this.event.id).fontSize(12).fontColor('#b3261e')}
        if(this.event.localPath){
          Text('Downloaded '+this.event.mediaBytes+' bytes').id('message-media-ready-'+this.event.id).fontSize(12)
          Text(this.event.localPath).id('message-file-'+this.event.id).fontSize(11).copyOption(CopyOptions.LocalDevice)
        } else {Button('Download file').id('message-open-media-'+this.event.id).enabled(!this.busy&&(!!this.event.mediaSource||!!this.event.id)).onClick(()=>this.onOpenMedia(this.event))}
      }
      if(this.event.msgtype==='audio'){
        Text('Encrypted voice').id('message-media-'+this.event.id).fontSize(12)
        if(this.event.mediaError){Text(this.event.mediaError).id('message-media-error-'+this.event.id).fontSize(12).fontColor('#b3261e')}
        if(this.event.localPath){
          Text('Downloaded '+this.event.mediaBytes+' bytes').id('message-media-ready-'+this.event.id).fontSize(12)
          Text(this.event.localPath).id('message-voice-'+this.event.id).fontSize(11).copyOption(CopyOptions.LocalDevice)
        } else {Button('Download voice').id('message-open-media-'+this.event.id).enabled(!this.busy&&(!!this.event.mediaSource||!!this.event.id)).onClick(()=>this.onOpenMedia(this.event))}
      }
      if(this.event.edited){Text('Edited').id('message-edited-'+this.event.id).fontSize(11)}
      if(this.event.sendState===1){Text('Sending…').fontSize(11)}
      if(this.event.sendState===2||this.event.sendError){Text('Not sent: '+this.event.sendError).fontSize(12).fontColor('#b3261e')}
      if(this.event.reactions.length){Row({space:6}){ForEach(this.event.reactions,(reaction:MatrixReaction)=>{
        if(this.pinnedRow){Text(reaction.key+' '+reaction.count).fontSize(12)}
        else{Button(reaction.key+' '+reaction.count).fontSize(12).enabled(!this.busy).onClick(()=>this.onReaction(this.event.eventId,reaction.key))}
      },(reaction:MatrixReaction)=>JSON.stringify(reaction))}}
      Text(new Date(this.event.timestamp).toLocaleString()).fontSize(11).fontColor('#555555')
      if(this.showReceipts&&this.event.receiptText){
        Button(this.event.receiptText)
          .id('message-receipts-'+this.event.id).type(ButtonType.Normal).fontSize(12)
          .fontColor('#555555').backgroundColor(Color.Transparent).onClick(()=>this.onOpenReceipts(this.event))
      }
      if(this.event.message&&!this.pinnedRow){Button('•••').id('message-actions-'+this.event.id).height(28).enabled(!this.busy).onClick(()=>this.onActions(this.event))}
    }.id((this.focused?'focused-event-':'event-')+this.event.id).width('100%').alignItems(HorizontalAlign.Start).padding(12).backgroundColor(this.event.own?'#d8f4e9':'#eeeeee').borderRadius(10)
      .border({width:this.focused?2:0,color:'#0a695b'})
  }
}

@Entry @Component struct Index {
  @State server: string = 'https://matrix.org';
  @State username: string = '';
  @State password: string = '';
  @State account: string = '';
  @State screen: string = 'Welcome';
  @State busy: boolean = false;
  @State error: string = '';
  @State private oidcLogoutUrl: string = '';
  @State passwordSupported: boolean = false;
  @State rooms: MatrixRoom[] = [];
  @State roomQuery: string = '';
  @State unreadRoomsOnly: boolean = false;
  @State syncRequested: boolean = false;
  @State syncError: string = '';
  @State room:MatrixRoom={id:'',name:'',topic:'',encrypted:false,membership:0};
  @State roomName:string='';
  @State roomTopic:string='';
  @State roomTarget:string='';
  @State inviteUser:string='';
  @State notice:string='';
  @State accountDeactivationAvailable:boolean=false;
  @State deactivationPassword:string='';
  @State deactivationEraseData:boolean=false;
  @State deactivationPhase:'form'|'confirming'|'submitting'|'failed'='form';
  @State messages:TimelineMessage[]=[];
  @State messageText:string='';
  @State timelineError:string='';
  @State timelineStart:boolean=false;
  @State pinnedSupported:boolean=false;
  @State slidingSyncSettingAvailable: boolean = false;
  @State simplifiedSlidingSync: boolean = false;
  @State sharePresence: boolean = true;
  private elementConfig = defaultElementAppConfig();
  private elementFlags: ElementFeatureFlags = new ElementFeatureFlags();
  @State elementPrefs: ElementUserPreferences = defaultElementPreferences();
  @State elementDiagStatus: string = '';
  @State exBenchStatus: string = 'IDLE';
  @State exBenchSummary: string = 'Select an Element X migration module below.';
  @State typingUsers: string[] = [];
  @State typingText: string = '';
  @State receiptDetails: MatrixReadReceipt[] = [];
  @State profileId: string = '';
  @State memberProfile: MatrixUserProfile | null = null;
  @State profileBlocked: boolean | null = null;
  @State profileAvatarPath: string = '';
  @State profileAvatarExpanded: boolean = false;
  @State profileLinkCopied: boolean = false;
  private pendingProfileDirectRooms: Map<string,string> = new Map<string,string>();
  private presenceNames: Map<string,string> = new Map<string,string>();
  private presenceNamesRefreshAfter: number = 0;
  @State roomReadState: MatrixRoomReadState | null = null;
  @State pinnedEnabled:boolean=false;
  @State canPinEvents:boolean=false;
  @State canRedactPinnedOwn:boolean=false;
  @State canRedactPinnedOther:boolean=false;
  @State pinnedSourceEnabled:boolean=false;
  @State pinnedSource:MatrixEventSource|null=null;
  @State pinnedSourceEventId:string='';
  @State pinnedForwardEventId:string='';
  @State pinnedForwardTargets:string[]=[];
  @State pinnedEvents:TimelineMessage[]=[];
  @State pinnedBannerIndex:number=0;
  @State pinnedVisibleCount:number=20;
  @State pinnedStatus:string='idle';
  @State pinnedError:string='';
  @State focusedTimeline:boolean=false;
  @State focusedEventId:string='';
  @State composeMode:string='';
  @State composeTarget:string='';
  @State members:MatrixMember[]=[];
  @State memberQuery:string='';
  @State memberReason:string='';
  @State canKick:boolean=false;
  @State canBan:boolean=false;
  @State recoveryState:string='';
  @State identityResetAvailable:boolean=false;
  @State identityResetMode:string='';
  @State identityResetPassword:string='';
  @State identityResetBrowserOpened:boolean=false;
  @State identityResetMessage:string='';
  @State identityResetError:string='';
  @State identityResetWaiting:boolean=false;
  @State identityResetCancelling:boolean=false;
  private identityResetUrl:string='';
  @State deviceVerification:MatrixVerificationSnapshot|null=null;
  @State deviceVerificationError:string='';
  private readingVerification:boolean=false;
  @State verificationState:string='';
  @State backupState:string='';
  @State deviceFingerprint:string='';
  @State identityKey:string='';
  @State isLastDevice:boolean=false;
  @State recoveryKey:string='';
  @State recoverInput:string='';
  @State pushRegistered:boolean=false;
  @State pushStatus:string='Not registered';
  @State pushKey:string='harmony-native-pushkey-v1';
  @State pushAppId:string='io.element.x.harmony.integration';
  // Dendrite rejects non-HTTPS push gateways; registration does not require the host to be reachable.
  @State pushGateway:string='https://push.element.harmony.invalid/_matrix/push/v1/notify';
  @State callActive:boolean=false;
  @State callParticipants:string='';
  @State callNotifySent:boolean=false;
  @State sessionDeviceId:string='';
  @State accountDisplayName:string='';
  @State displayNameInput:string='';
  @State defaultEncryptedMode:string='';
  @State roomMentionEnabled:boolean=false;
  @State inviteForMeEnabled:boolean=false;
  @State callRuleEnabled:boolean=false;
  private timelineTimer:number=-1;
  private readingTimeline:boolean=false;
  private timelineSnapshot:string='';
  private readingPinned:boolean=false;
  private pinnedSnapshot:string='';
  private pinnedReturnScreen:string='Conversation';
  private pendingPinnedFocus:string='';
  private timelineScroller:Scroller=new Scroller();
  private composeController:TextAreaController=new TextAreaController();
  private followTail:boolean=true;
  private visibleReceiptEvent: string = '';
  private visibleReceiptItem: string = '';
  private lastReceiptEvent: string = '';
  private receiptSending: boolean = false;
  private receiptTimeline: number = 0;
  private receiptRetryAfter: number = 0;
  private typingUntil: number = 0;
  private typingSentAt: number = 0;
  private typingInFlight: boolean = false;
  private mediaLoading:Set<string>=new Set();
  @State mediaEpoch:number=0;
  private refreshTimer: number = -1;
  private readingRooms: boolean = false;
  private readingMembers:boolean=false;
  private client: MatrixClient = new MatrixClient();
  @State private oidcSupported:boolean=false;
  @State private oidcLoginPending:boolean=false;
  private queuedOidcRedirect:string='';
  private oidcLoginState:string='';
  private directory(): string { return (getContext(this) as common.UIAbilityContext).filesDir; }
  private async connect(): Promise<void> {
    // The IME may already have detached after a native keyboard-hide action.
    // Its optional dismissal must not turn a valid server connection into failure.
    await inputMethod.getController().stopInputSession().catch(() => false);
    const server = this.server.trim().replace(/\/+$/, '');
    if (!isPermittedHomeserver(server)) throw new Error('Enter a valid secure homeserver address');
    await this.client.open(this.directory(), server, this.configuredSlidingSync()); this.server = server;
    if (await this.client.restore()) { await this.openRooms(); return; }
    const methods=await this.client.loginMethods();
    this.passwordSupported=methods.password;this.oidcSupported=methods.oidc;this.screen='Sign in';
  }
  private async action(work: () => Promise<void>): Promise<void> {
    if (this.busy) return; this.busy = true; this.error = '';
    try { await work(); } catch (error) { this.error = (error as Error).message; } finally {
      this.busy=false;
      const redirect=this.queuedOidcRedirect;this.queuedOidcRedirect='';
      if(redirect)this.acceptOidcRedirect(redirect);
    }
  }
  private async signIn(): Promise<void> {
    const password = this.password; this.password = '';
    await this.client.login(this.username.trim(), password);
    await this.completeSignIn();
  }
  private async completeSignIn():Promise<void>{
    this.oidcLogoutUrl = '';
    const file = fs.openSync(this.directory() + '/homeserver.txt', fs.OpenMode.CREATE | fs.OpenMode.READ_WRITE | fs.OpenMode.TRUNC);
    try { fs.writeSync(file.fd, this.server); fs.fsyncSync(file.fd); } finally { fs.closeSync(file); }
    await this.openRooms();
  }
  private async startBrowserSignIn():Promise<void>{
    const address=await this.client.startOidcLogin(this.directory());
    try{
      if(!this.isBrowserSignOutAddress(address))throw new Error('The homeserver returned an invalid browser sign-in address');
      const state=new url.URL(address).searchParams.getAll('state');
      if(state.length!==1||!state[0])throw new Error('The browser sign-in request is missing its session state');
      this.oidcLoginState=state[0];
      this.oidcLoginPending=true;
      const context=getContext(this) as common.UIAbilityContext;
      await context.startAbility({action:'ohos.want.action.viewData',uri:address});
    }catch(error){
      try{await this.cancelBrowserSignIn();}catch(_){}
      throw error as Error;
    }
  }
  private async cancelBrowserSignIn():Promise<void>{
    this.oidcLoginPending=false;this.queuedOidcRedirect='';this.oidcLoginState='';
    await this.client.cancelOidcLogin();
  }
  private acceptOidcRedirect(uri:string):void{
    if(!this.oidcLoginPending||this.screen!=='Sign in')return;
    try{
      const parameters=new url.URL(uri).searchParams;
      const state=parameters.getAll('state');
      const code=parameters.getAll('code');const error=parameters.getAll('error');
      if(state.length!==1||state[0]!==this.oidcLoginState||code.length+error.length!==1||!(code[0]||error[0]))return;
    }catch(_){return;}
    if(this.busy){this.queuedOidcRedirect=uri;return;}
    this.oidcLoginPending=false;this.oidcLoginState='';
    this.action(async()=>{await this.client.finishOidcLogin(uri);await this.completeSignIn();});
  }
  private async changeHomeserver():Promise<void>{
    this.oidcLoginPending=false;this.queuedOidcRedirect='';this.oidcLoginState='';
    await this.client.close();this.password='';this.screen='Welcome';
  }
  private async openRooms(): Promise<void> {
    this.account = await this.client.userId(); this.screen = 'Rooms'; this.syncError = '';
    const presencePath = this.client.sharePresencePreferencePath();
    this.sharePresence = !fs.accessSync(presencePath) || fs.readTextSync(presencePath) === '1';
    this.pinnedSupported=await this.client.supportsPinnedMessages();
    const pinnedPath=this.pinnedFeaturePath();
    this.pinnedEnabled=this.pinnedSupported&&fs.accessSync(pinnedPath)&&fs.readTextSync(pinnedPath)==='1';
    const sourcePath=this.pinnedSourcePath();
    this.pinnedSourceEnabled=this.pinnedSupported&&fs.accessSync(sourcePath)&&fs.readTextSync(sourcePath)==='1';
    await this.client.startSync(); this.syncRequested = true; await this.readRooms();
    if (this.refreshTimer >= 0) clearInterval(this.refreshTimer);
    this.refreshTimer = setInterval(() => { if(!this.busy){if (['Rooms','Room details','Conversation','Forward pinned message'].includes(this.screen)) this.readRooms();else if(this.screen==='Members')this.refreshMembers();else if(this.screen==='Security')this.refreshDeviceVerification();} },5000);
  }
  private async readRooms(): Promise<void> {
    if (this.readingRooms) return; this.readingRooms = true;
    try { this.rooms = (await this.client.rooms()).filter((room:MatrixRoom)=>room.membership!==3);const current=this.rooms.find((room:MatrixRoom)=>room.id===this.room.id);if(current){if(this.roomName===this.room.name)this.roomName=current.name;if(this.roomTopic===this.room.topic)this.roomTopic=current.topic;this.room=current;if(this.screen==='Room details'&&current.readState)this.roomReadState=current.readState;} this.syncError = ''; }
    catch (error) { this.syncError = (error as Error).message; }
    finally { this.readingRooms = false; }
  }
  private async signOut(): Promise<void> {
    if (this.refreshTimer >= 0) { clearInterval(this.refreshTimer); this.refreshTimer = -1; }
    const logoutUrl = await this.client.logout();
    this.clearSignedInState();
    if (!logoutUrl) return;
    if (!this.isBrowserSignOutAddress(logoutUrl)) {
      throw new Error('The homeserver returned an invalid browser sign-out address.');
    }
    this.oidcLogoutUrl = logoutUrl;
    await this.openBrowserSignOut();
  }
  private clearSignedInState():void{
    if(this.refreshTimer>=0){clearInterval(this.refreshTimer);this.refreshTimer=-1;}
    if(this.timelineTimer>=0){clearInterval(this.timelineTimer);this.timelineTimer=-1;}
    this.typingUsers=[];this.typingUntil=0;this.typingSentAt=0;this.receiptTimeline++;
    this.clearPresenceLabels();
    this.pendingProfileDirectRooms.clear();
    this.syncRequested=false;this.rooms=[];this.account='';this.roomQuery='';this.unreadRoomsOnly=false;
    this.clearPinnedRoom();this.clearDeactivationForm();this.accountDeactivationAvailable=false;
    this.recoveryState='';this.verificationState='';this.backupState='';this.deviceFingerprint='';this.identityKey='';this.recoveryKey='';this.recoverInput='';
    this.clearIdentityReset();this.identityResetAvailable=false;this.identityResetMessage='';
    this.deviceVerification=null;this.deviceVerificationError='';
    this.pushRegistered=false;this.pushStatus='Not registered';
    this.callActive=false;this.callParticipants='';this.callNotifySent=false;this.sessionDeviceId='';
    this.accountDisplayName='';this.displayNameInput='';
    this.defaultEncryptedMode='';this.roomMentionEnabled=false;this.inviteForMeEnabled=false;this.callRuleEnabled=false;
    this.screen='Welcome';this.oidcLogoutUrl='';
  }
  private clearDeactivationForm():void{
    this.deactivationPassword='';this.deactivationEraseData=false;this.deactivationPhase='form';
  }
  private closeDeactivation():void{
    this.clearDeactivationForm();this.screen='Settings';
  }
  private async submitDeactivation():Promise<void>{
    if(!this.deactivationPassword||!['confirming','failed'].includes(this.deactivationPhase))return;
    this.deactivationPhase='submitting';
    let cleaned=false;
    try{cleaned=await this.client.deactivateAccount(this.deactivationPassword,this.deactivationEraseData);}
    catch(_error){this.deactivationPhase='failed';return;}
    this.clearSignedInState();
    this.notice=cleaned?'Account deactivated':'Account deactivated. Some local data could not be cleared.';
  }
  private isBrowserSignOutAddress(value: string): boolean {
    if (/\s/.test(value)) return false;
    try {
      const endpoint = new url.URL(value);
      return ((endpoint.protocol === 'https:' && !!endpoint.hostname)||isLoopbackBrowserAddress(value)) && !endpoint.username && !endpoint.password;
    } catch (_) { return false; }
  }
  private async openBrowserSignOut(): Promise<void> {
    if (!this.oidcLogoutUrl) return;
    const context = getContext(this) as common.UIAbilityContext;
    try {
      await context.startAbility({ action: 'ohos.want.action.viewData', uri: this.oidcLogoutUrl });
      this.oidcLogoutUrl = '';
    } catch (_) {
      throw new Error('Could not open the browser to finish sign-out.');
    }
  }
  private async refreshEncryption():Promise<void>{
    const status:MatrixEncryptionStatus=await this.client.encryptionStatus();
    this.recoveryState=status.recoveryState;this.verificationState=status.verificationState;this.backupState=status.backupState;
    this.deviceFingerprint=status.ed25519Key;this.identityKey=status.curve25519Key;this.isLastDevice=status.isLastDevice;
    this.identityResetAvailable=status.identityResetAvailable===true;
  }
  private async openSecurity():Promise<void>{
    this.screen='Security';this.recoveryKey='';this.recoverInput='';
    await this.refreshEncryption();
    await this.refreshDeviceVerification();
    try{this.sessionDeviceId=await this.client.deviceId();}catch(error){this.sessionDeviceId='';}
  }
  private async refreshDeviceVerification():Promise<void>{
    if(this.readingVerification)return;
    this.readingVerification=true;
    try{
      const previous=this.deviceVerification?.verification.phase;
      const status=await this.client.verificationStatus();
      this.deviceVerification=status.state||null;
      this.deviceVerificationError='';
      if(previous!=='done'&&this.deviceVerification?.verification.phase==='done')await this.refreshEncryption();
    }catch(error){
      this.deviceVerificationError=(error as Error).message || 'Could not read device verification';
    }finally{
      this.readingVerification=false;
    }
  }
  private async verifyDevice(action:MatrixVerificationAction):Promise<void>{
    await this.client.deviceVerification(action,this.deviceVerification?.incoming?.flowId||'');
    await this.refreshDeviceVerification();
  }
  private async refreshIdentity():Promise<void>{
    this.account=await this.client.userId();
    try{this.sessionDeviceId=await this.client.deviceId();}catch(error){this.sessionDeviceId='';}
    try{this.accountDisplayName=await this.client.displayName();}catch(error){this.accountDisplayName='';}
    this.displayNameInput=this.accountDisplayName;
  }
  private async refreshNotificationRules():Promise<void>{
    const rules:MatrixNotificationRules=await this.client.notificationRules();
    this.defaultEncryptedMode=rules.defaultEncryptedMode;
    this.roomMentionEnabled=rules.roomMentionEnabled;
    this.inviteForMeEnabled=rules.inviteForMeEnabled;
    this.callRuleEnabled=rules.callEnabled;
  }
  private async openSettings():Promise<void>{
    this.screen='Settings';this.accountDeactivationAvailable=await this.client.canDeactivateAccount();
    const preference = await this.client.slidingSyncPreference();
    this.slidingSyncSettingAvailable = preference !== 'unsupported';
    this.simplifiedSlidingSync = this.configuredSlidingSync() ?? (preference === 'native');
    await this.refreshIdentity();await this.refreshNotificationRules();
  }
  private async saveDisplayName():Promise<void>{
    await this.client.setDisplayName(this.displayNameInput);
    await this.refreshIdentity();
  }
  private async toggleRoomMention():Promise<void>{
    const next=!this.roomMentionEnabled;
    this.notice='Updating room mentions…';
    try{
      await this.client.setRoomMentionEnabled(next);
      await this.refreshNotificationRules();
      this.notice='Room mentions '+(this.roomMentionEnabled?'on':'off');
    }catch(error){
      this.notice='Room mentions update failed';
      throw error as Error;
    }
  }
  private async toggleInviteForMe():Promise<void>{
    const next=!this.inviteForMeEnabled;
    this.notice='Updating invite rule…';
    try{
      await this.client.setInviteForMeEnabled(next);
      await this.refreshNotificationRules();
      this.notice='Invites for me '+(this.inviteForMeEnabled?'on':'off');
    }catch(error){
      this.notice='Invite rule update failed';
      throw error as Error;
    }
  }
  private async setEncryptedMentionsOnly():Promise<void>{
    this.notice='Updating encrypted default…';
    try{
      await this.client.setDefaultEncryptedNotificationMode(2);
      await this.refreshNotificationRules();
      this.notice='Encrypted default updated';
    }catch(error){
      this.notice='Encrypted default update failed';
      throw error as Error;
    }
  }
  private async setEncryptedAllMessages():Promise<void>{
    this.notice='Updating encrypted default…';
    try{
      await this.client.setDefaultEncryptedNotificationMode(1);
      await this.refreshNotificationRules();
      this.notice='Encrypted default updated';
    }catch(error){
      this.notice='Encrypted default update failed';
      throw error as Error;
    }
  }
  private async refreshCallStatus():Promise<void>{
    const status=await this.client.callStatus(this.room.id);
    this.callActive=status.active;this.callParticipants=(status.participants||[]).join(', ');
  }
  private async sendCallNotify():Promise<void>{
    await this.client.sendCallNotify(this.room.id);
    this.callNotifySent=true;await this.refreshCallStatus();
  }
  private async enableRecovery():Promise<void>{
    this.recoveryKey=await this.client.enableRecovery();
    await this.refreshEncryption();
  }
  private async submitRecover():Promise<void>{
    const key=this.recoverInput;this.recoverInput='';
    await this.client.recover(key);await this.refreshEncryption();
  }
  private clearIdentityReset():void{
    this.identityResetMode='';this.identityResetPassword='';this.identityResetUrl='';this.identityResetBrowserOpened=false;
    this.identityResetError='';
  }
  private async startIdentityReset():Promise<void>{
    if(this.verificationState!=='UNVERIFIED')throw new Error('Identity reset is available when this session cannot be verified');
    this.identityResetMessage='';
    const request=await this.client.startIdentityReset();
    this.recoveryKey='';this.recoverInput='';
    if(request.mode==='complete'){
      await this.waitForIdentityVerification();
    }else{
      this.identityResetMode=request.mode;this.identityResetUrl=request.url||'';
      await this.refreshEncryption();
    }
  }
  private async openIdentityResetApproval():Promise<void>{
    if(!this.isBrowserSignOutAddress(this.identityResetUrl))throw new Error('Invalid identity approval address');
    const context=getContext(this) as common.UIAbilityContext;
    await context.startAbility({action:'ohos.want.action.viewData',uri:this.identityResetUrl});
    this.identityResetBrowserOpened=true;
  }
  private async finishIdentityReset():Promise<void>{
    this.identityResetWaiting=true;this.identityResetError='';
    try{
      await this.client.finishIdentityReset(this.identityResetPassword);
    }catch(error){
      if(!this.identityResetCancelling&&this.identityResetMode){
        this.identityResetError=(error as Error).message||'Could not confirm the identity reset';
      }
      return;
    }finally{this.identityResetWaiting=false;}
    await this.waitForIdentityVerification();
  }
  private async waitForIdentityVerification():Promise<void>{
    this.identityResetMode='verifying';this.identityResetPassword='';this.identityResetUrl='';this.identityResetBrowserOpened=false;
    for(let attempt=0;attempt<12;attempt++){
      await this.refreshEncryption();
      if(this.verificationState==='VERIFIED'){
        this.clearIdentityReset();this.identityResetMessage='Encryption identity reset';return;
      }
      await new Promise<void>(resolve=>{setTimeout(resolve,500);});
    }
  }
  private async cancelIdentityReset():Promise<void>{
    try{if(!await this.client.cancelIdentityReset())return;}
    finally{this.identityResetPassword='';}
    this.clearIdentityReset();this.identityResetMessage='Identity reset cancelled';
    await this.refreshEncryption();
  }
  private async cancelBrowserIdentityReset():Promise<void>{
    if(this.identityResetCancelling)return;
    this.identityResetCancelling=true;
    try{await this.cancelIdentityReset();}
    catch(error){this.error=(error as Error).message;}
    finally{this.identityResetCancelling=false;}
  }
  private openNotifications():void{
    this.screen='Notifications';
    this.pushStatus=this.pushRegistered?'Registered':'Not registered';
  }
  private async registerPusher():Promise<void>{
    await this.client.setPusher(this.pushKey,this.pushAppId,this.pushGateway,'Element X Harmony');
    this.pushRegistered=true;this.pushStatus='Registered';
  }
  private async unregisterPusher():Promise<void>{
    await this.client.deletePusher(this.pushKey,this.pushAppId);
    this.pushRegistered=false;this.pushStatus='Not registered';
  }
  private async openRoom(room:MatrixRoom):Promise<void> {
    this.room=room;this.roomName=room.name;this.roomTopic=room.topic;this.inviteUser='';this.notice='';
    this.roomReadState = null;
    this.callActive=false;this.callParticipants='';this.callNotifySent=false;this.screen='Room details';
    if (room.membership === 2) await this.refreshRoomReadState(room.id);
    await this.refreshCallStatus();
  }
  private async refreshRoomReadState(id: string): Promise<void> {
    const state = await this.client.roomReadState(id);
    if (this.room.id === id && this.screen === 'Room details') this.roomReadState = state;
  }
  private async changeRoomReadState(id: string, unread: boolean): Promise<void> {
    if (unread) await this.client.setRoomUnread(id, true);
    else await this.client.markRoomRead(id, this.sharePresence);
    const state: MatrixRoomReadState = {
      markedUnread: unread, hasUnread: unread, matchesUnreadFilter: unread,
      hasMentions: unread && (this.rooms.find((item: MatrixRoom) => item.id === id)?.readState?.hasMentions ?? false)
    };
    if (this.room.id === id && this.screen === 'Room details') {
      this.roomReadState = state;
    }
    this.rooms = this.rooms.map((item: MatrixRoom) => item.id === id ? {
      id: item.id, name: item.name, topic: item.topic, encrypted: item.encrypted, membership: item.membership, readState: state
    } : item);
    this.notice = unread ? 'Marked as unread' : 'Marked as read';
  }
  private displayedRooms(): MatrixRoom[] {
    const query = this.roomQuery.toLowerCase();
    return this.rooms.filter((room: MatrixRoom) => (!this.unreadRoomsOnly ||
      (room.membership === 2 && room.readState?.matchesUnreadFilter === true)) &&
      (room.name + ' ' + room.id).toLowerCase().includes(query));
  }
  private async roomReadActions(room: MatrixRoom): Promise<void> {
    if (room.membership !== 2) return;
    const read = await this.client.roomReadState(room.id);
    if (this.screen !== 'Rooms') return;
    const unread = !read.hasUnread;
    ActionSheet.show({ title: room.name || room.id, message: '', sheets: [{
      title: unread ? 'Mark as unread' : 'Mark as read',
      action: () => { this.action(() => this.changeRoomReadState(room.id, unread)); }
    }] });
  }
  private async newRoom():Promise<void> {const id=await this.client.createRoom(this.roomName,this.roomTopic);await this.readRooms();const room=this.rooms.find((item:MatrixRoom)=>item.id===id);if(room)await this.openRoom(room);else {this.screen='Rooms';this.notice='Room created. Waiting for sync.';}}
  private async joinRoom():Promise<void> {await this.client.joinRoom(this.roomTarget);this.roomTarget='';this.screen='Rooms';await this.readRooms();}
  private async leaveRoom():Promise<void> {await this.client.leaveRoom(this.room.id);this.screen='Rooms';await this.readRooms();}
  private async loadMembers():Promise<void>{this.screen='Members';await this.refreshMembers();}
  private async refreshMembers():Promise<void>{if(this.readingMembers)return;this.readingMembers=true;const id=this.room.id;try{const value=await this.client.members(id);if(this.screen==='Members'&&this.room.id===id){this.members=value.members;this.canKick=value.canKick;this.canBan=value.canBan;}}catch(error){this.error=(error as Error).message;}finally{this.readingMembers=false;}}
  private canModerate(member:MatrixMember):boolean {const own=this.members.find((item:MatrixMember)=>item.id===this.account);if(!own||member.id===this.account)return false;if(own.powerInfinite)return !member.powerInfinite;if(member.powerInfinite)return false;return own.power!==null&&member.power!==null&&own.power>member.power;}
  private moderate(member:MatrixMember,action:string,label:string):void {
    AlertDialog.show({title:label+' '+(member.name||member.id)+'?',message:this.memberReason||'This changes their access to this room.',primaryButton:{value:'Cancel',action:()=>{}},secondaryButton:{value:label,action:()=>{this.action(async()=>{await this.client.moderate(this.room.id,member.id,action,this.memberReason);this.memberReason='';await this.loadMembers();this.notice=label+' completed';});}}});
  }
  private async openConversation():Promise<void>{
    await this.readRooms();
    this.receiptTimeline++;
    this.typingUsers=[];this.typingUntil=0;this.typingSentAt=0;
    this.clearPresenceLabels();
    this.visibleReceiptEvent = '';
    this.visibleReceiptItem = '';
    this.lastReceiptEvent = '';
    this.receiptRetryAfter = 0;
    this.messages=[];this.timelineSnapshot='';this.timelineError='';this.timelineStart=false;this.messageText='';this.composeMode='';this.composeTarget='';this.followTail=true;
    this.clearPinnedRoom();
    try {
      const state = await this.client.roomReadState(this.room.id);
      if (state.markedUnread) await this.client.setRoomUnread(this.room.id, false);
    } catch (error) { this.notice = (error as Error).message; }
    await this.client.openTimeline(this.room.id);this.screen='Conversation';await this.readTimeline();
    this.refreshPresenceNames();
    if(this.pinnedEnabled)this.readPinnedEvents();
    if(this.timelineTimer>=0)clearInterval(this.timelineTimer);
    this.timelineTimer=setInterval(()=>{
      this.refreshTypingNotice();
      if(this.busy)return;
      if(this.screen==='Conversation'){this.readTimeline();this.sendVisibleReadReceipt();this.refreshTypingUsers();this.refreshPresenceNames();}
      if(this.pinnedEnabled&&(this.screen==='Conversation'||this.screen==='Pinned messages')&&this.pinnedStatus!=='failed')this.readPinnedEvents();
    },2000);
  }
  private clearPresenceLabels():void{
    this.presenceNames.clear();
    this.presenceNamesRefreshAfter=0;
    this.typingText='';
    this.receiptDetails=[];
    this.closeMemberProfile();
  }
  private closeMemberProfile():void{
    this.profileId='';this.memberProfile=null;this.profileBlocked=null;
    this.profileAvatarPath='';this.profileAvatarExpanded=false;this.profileLinkCopied=false;
  }
  private async openMemberProfile(id:string):Promise<void>{
    this.receiptDetails=[];
    this.closeMemberProfile();
    this.typingUntil=0;
    await this.refreshTypingNotice();
    this.profileId=id;
    await this.refreshMemberProfile();
  }
  private async refreshMemberProfile():Promise<void>{
    const id=this.profileId;
    let roomMember:MatrixMember|undefined=undefined;
    try{
      const current=await this.client.members(this.room.id);
      roomMember=current.members.find((member:MatrixMember)=>member.id===id);
    }catch(_){
      // The original room-member route falls back to the global Matrix profile.
    }
    this.memberProfile=roomMember?{id:roomMember.id,name:roomMember.name,avatar:roomMember.avatar}:await this.client.userProfile(id);
    if(id!==this.account)this.profileBlocked=await this.client.isUserBlocked(id);
    const avatar=this.memberProfile.avatar;
    this.profileAvatarPath='';
    if(!avatar.startsWith('mxc://'))return;
    try{
      const directory=(getContext(this) as common.UIAbilityContext).cacheDir+'/profile-media';
      this.ensureDirectory(directory);
      this.profileAvatarPath=await this.client.getProfileAvatar(avatar,directory);
    }catch(_){this.profileAvatarPath='';}
  }
  private confirmProfileBlock():void{
    if(this.profileBlocked===null)return;
    const id=this.profileId;
    const blocked=!this.profileBlocked;
    const title=blocked?'Block user':'Unblock user';
    const message=blocked?'Blocked users won’t be able to send you messages and all their messages will be hidden. You can unblock them anytime.':
      'You’ll be able to see all messages from them again.';
    AlertDialog.show({title:title,message:message,
      primaryButton:{value:'Cancel',action:()=>{}},
      secondaryButton:{value:blocked?'Block':'Unblock',action:()=>this.action(async()=>{
        await this.client.setUserBlocked(id,blocked);
        this.profileBlocked=await this.client.isUserBlocked(id);
      })}});
  }
  private async openProfileDirectRoom():Promise<void>{
    const user=this.profileId;
    let id=this.pendingProfileDirectRooms.get(user);
    if(!id){
      id=await this.client.startDirectRoom(user);
      this.pendingProfileDirectRooms.set(user,id);
    }
    for(let attempt=0;attempt<12;++attempt){
      await this.readRooms();
      const room=this.rooms.find((candidate:MatrixRoom)=>candidate.id===id);
      if(room){
        if(this.screen==='Conversation')await this.closeConversation();
        else this.closeMemberProfile();
        await this.openRoom(room);
        await this.openConversation();
        this.pendingProfileDirectRooms.delete(user);
        return;
      }
      await new Promise<void>((resolve:()=>void)=>setTimeout(resolve,500));
    }
    throw new Error('The direct conversation is still syncing. You can retry to open it.');
  }
  private async copyMemberProfile():Promise<void>{
    const link='https://matrix.to/#/'+encodeURIComponent(this.profileId);
    await pasteboard.getSystemPasteboard().setData(pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN,link));
    this.profileLinkCopied=true;
  }
  private presenceName(id:string):string{
    return this.presenceNames.get(id)||id;
  }
  private updateTypingText():void{
    const names=this.typingUsers.map((id:string)=>this.presenceName(id));
    if(names.length<2){this.typingText=names.length===1?names[0]+' is typing':'';return;}
    if(names.length===2){this.typingText=names[0]+' and '+names[1]+' are typing';return;}
    const others=names.length-2;
    this.typingText=names[0]+', '+names[1]+' and '+others+(others===1?' other':' others')+' are typing';
  }
  private visibleReceipts(event:TimelineMessage):MatrixReadReceipt[]{
    return event.readReceipts.filter((receipt:MatrixReadReceipt)=>receipt.userId!==this.account&&receipt.userId!==event.sender);
  }
  private updateReceiptText(event:TimelineMessage):void{
    const names=this.visibleReceipts(event).map((receipt:MatrixReadReceipt)=>this.presenceName(receipt.userId));
    if(names.length<2){event.receiptText=names.length===1?'Read by '+names[0]:'';return;}
    event.receiptText='Read by '+names[0]+' and '+(names.length===2?names[1]:(names.length-1)+' others');
  }
  private async refreshPresenceNames():Promise<void>{
    if(!this.sharePresence||AppStorage.get<boolean>('matrixForeground')!==true||Date.now()<this.presenceNamesRefreshAfter)return;
    const timeline=this.receiptTimeline;
    const roomId=this.room.id;
    this.presenceNamesRefreshAfter=Date.now()+10000;
    try{
      const result=await this.client.members(roomId);
      if(timeline!==this.receiptTimeline||roomId!==this.room.id)return;
      this.presenceNames=new Map<string,string>();
      result.members.forEach((member:MatrixMember)=>{
        if(member.name)this.presenceNames.set(member.id,member.ambiguous?member.name+' ('+member.id+')':member.name);
      });
      this.updateTypingText();
      this.messages.forEach((event:TimelineMessage)=>this.updateReceiptText(event));
    }catch(_){
      // The current label or Matrix ID remains available until member sync recovers.
    }
  }
  private draftChanged(value:string):void{
    this.messageText=value;
    this.typingUntil=value.length>0?Date.now()+3500:0;
    this.refreshTypingNotice();
  }
  private async refreshTypingNotice():Promise<void>{
    const canShare=this.sharePresence&&this.screen==='Conversation'&&AppStorage.get<boolean>('matrixForeground')===true;
    if(!canShare)this.typingUntil=0;
    if(this.typingInFlight)return;
    const now=Date.now();
    const typing=now<this.typingUntil;
    if(typing ? now-this.typingSentAt<3000 : this.typingSentAt===0)return;
    const timeline=this.receiptTimeline;
    this.typingInFlight=true;
    try{
      await this.client.sendTypingNotice(this.room.id,typing);
      if(timeline===this.receiptTimeline)this.typingSentAt=typing?now:0;
    }catch(_){
      // A later composer update or timer can retry a transient typing request.
    }finally{this.typingInFlight=false;}
  }
  private async refreshTypingUsers():Promise<void>{
    if(!this.sharePresence||AppStorage.get<boolean>('matrixForeground')!==true){this.typingUsers=[];this.typingText='';return;}
    const timeline=this.receiptTimeline;
    try{
      const users=await this.client.typingUsers();
      if(timeline===this.receiptTimeline&&this.sharePresence&&this.screen==='Conversation'){
        this.typingUsers=users.filter((user:string)=>user!==this.account);
        this.updateTypingText();
      }
    }catch(_){if(timeline===this.receiptTimeline){this.typingUsers=[];this.typingText='';}}
  }
  private timelineViewportChanged(first: number, last: number): void {
    this.followTail = last >= this.messages.length - 1;
    if (this.screen !== 'Conversation' || this.focusedTimeline || this.pendingPinnedFocus) return;
    this.visibleReceiptItem = '';
    this.visibleReceiptEvent = '';
    for (let i = Math.min(last, this.messages.length - 1); i >= Math.max(first, 0); i--) {
      const row = this.messages[i];
      if (row.eventId || row.message) {
        this.visibleReceiptItem = row.id;
        this.visibleReceiptEvent = row.eventId;
        this.sendVisibleReadReceipt();
        return;
      }
    }
  }
  private async sendVisibleReadReceipt(): Promise<void> {
    const event = this.visibleReceiptEvent;
    if (AppStorage.get<boolean>('matrixForeground') !== true || this.receiptSending || !event ||
        event === this.lastReceiptEvent || Date.now() < this.receiptRetryAfter || this.screen !== 'Conversation' ||
        this.focusedTimeline || this.pendingPinnedFocus) return;
    const timeline = this.receiptTimeline;
    this.receiptSending = true;
    try {
      await this.client.timelineReadReceipt(this.room.id, event, this.sharePresence);
      if (this.receiptTimeline === timeline) this.lastReceiptEvent = event;
    } catch (_error) {
      if (this.receiptTimeline === timeline) this.receiptRetryAfter = Date.now() + 10000;
    } finally { this.receiptSending = false; }
  }
  private clearPinnedRoom():void{
    this.pinnedEvents=[];this.pinnedSnapshot='';this.pinnedStatus='idle';this.pinnedError='';this.canPinEvents=false;
    this.pinnedBannerIndex=0;this.pinnedReturnScreen='Conversation';
    this.canRedactPinnedOwn=false;this.canRedactPinnedOther=false;this.pinnedSource=null;this.pinnedSourceEventId='';
    this.pinnedForwardEventId='';this.pinnedForwardTargets=[];
    this.focusedTimeline=false;this.focusedEventId='';this.pendingPinnedFocus='';
  }
  private async readTimeline():Promise<void>{
    if(this.readingTimeline)return;
    this.readingTimeline=true;
    try{
      const follow=this.followTail&&!this.focusedTimeline;
      const messages=this.focusedTimeline?await this.client.focusedTimeline():await this.client.timeline();
      const snapshot=JSON.stringify(messages),changed=snapshot!==this.timelineSnapshot;
      if(changed){
        this.timelineSnapshot=snapshot;
        const previous=new Map<string,TimelineMessage>();
        this.messages.forEach((event:TimelineMessage)=>previous.set(event.id,event));
        this.messages=messages.map((event:MatrixEvent)=>{
          const existing=previous.get(event.id);
          const row=existing||new TimelineMessage(event);
          if(existing)row.update(event);
          this.updateReceiptText(row);
          return row;
        });
        if (this.visibleReceiptItem && !this.focusedTimeline) {
          const visible = this.messages.find((event: TimelineMessage) => event.id === this.visibleReceiptItem);
          this.visibleReceiptEvent = visible?.eventId || '';
          this.sendVisibleReadReceipt();
        }
      }
      this.timelineError='';this.queueMediaDownloads();
      const focus=this.pendingPinnedFocus;
      const index=focus?this.messages.findIndex((event:TimelineMessage)=>event.eventId===focus):-1;
      if(index>=0){
        this.pendingPinnedFocus='';this.focusedEventId=focus;
        setTimeout(()=>{if(this.screen==='Conversation'&&this.focusedEventId===focus)this.timelineScroller.scrollToIndex(index,false,ScrollAlign.CENTER);},80);
      }else if(follow&&changed&&!focus){
        setTimeout(()=>{if(this.screen==='Conversation'&&!this.pendingPinnedFocus&&!this.focusedTimeline)this.timelineScroller.scrollEdge(Edge.Bottom);},80);
      }
    }catch(error){this.timelineError=(error as Error).message;}finally{this.readingTimeline=false;}
  }
  private async readPinnedEvents(reset:boolean=false):Promise<void>{
    if(this.readingPinned)return;
    this.readingPinned=true;
    const roomId=this.room.id;
    try{
      if(reset||this.pinnedStatus==='idle'){
        this.pinnedStatus='loading';
        await this.client.openPinnedTimeline();
      }
      const events=await this.client.pinnedTimeline();
      if(roomId!==this.room.id||!['Conversation','Pinned messages'].includes(this.screen))return;
      const ids=new Set<string>();
      const distinct=events.filter((event:MatrixEvent)=>{
        const key=event.eventId||event.id;
        if(ids.has(key))return false;
        ids.add(key);
        return true;
      });
      const snapshot=JSON.stringify(distinct);
      if(snapshot!==this.pinnedSnapshot){
        this.pinnedSnapshot=snapshot;
        const current=this.pinnedEvents[this.pinnedBannerIndex];
        const previous=new Map<string,TimelineMessage>();
        this.pinnedEvents.forEach((event:TimelineMessage)=>previous.set(event.eventId||event.id,event));
        this.pinnedEvents=distinct.map((event:MatrixEvent)=>{
          const existing=previous.get(event.eventId||event.id);
          if(existing){existing.update(event);return existing;}
          return new TimelineMessage(event);
        });
        const selected=current?this.pinnedEvents.findIndex((event:TimelineMessage)=>event.eventId===current.eventId):-1;
        this.pinnedBannerIndex=selected<0?Math.max(0,this.pinnedEvents.length-1):selected;
      }
      this.pinnedStatus='loaded';
      let allowed=false;
      try{allowed=await this.client.canPinEvents();}catch(_permissionError){}
      let own=false;let other=false;
      try{const permissions=await this.client.pinnedRedactionPermissions();own=permissions.own;other=permissions.other;}catch(_permissionError){}
      if(roomId===this.room.id&&['Conversation','Pinned messages'].includes(this.screen)){
        this.canPinEvents=allowed;this.canRedactPinnedOwn=own;this.canRedactPinnedOther=other;
      }
    }catch(error){
      if(roomId===this.room.id&&['Conversation','Pinned messages'].includes(this.screen)){
        this.pinnedStatus='failed';this.pinnedError=(error as Error).message;
      }
    }finally{this.readingPinned=false;}
  }
  private async openPinnedMessages(returnScreen:string='Conversation'):Promise<void>{
    this.pinnedReturnScreen=returnScreen;
    this.pinnedVisibleCount=20;this.pinnedError='';this.screen='Pinned messages';
    await this.readPinnedEvents(this.pinnedStatus==='failed');
  }
  private async closePinnedMessages():Promise<void>{
    if(this.pinnedReturnScreen==='Room details')await this.closeConversation();
    else this.screen='Conversation';
  }
  private async openBannerMessage():Promise<void>{
    const event=this.pinnedEvents[this.pinnedBannerIndex];
    if(!event||!event.eventId)return;
    await this.jumpToPinnedMessage(event.eventId);
    const count=this.pinnedEvents.length;
    if(count>0)this.pinnedBannerIndex=(this.pinnedBannerIndex+count-1)%count;
  }
  private async setMessagePinned(eventId:string,pinned:boolean):Promise<void>{
    this.pinnedError='';
    try{await this.client.setPinned(eventId,pinned);await this.readPinnedEvents();}
    catch(error){
      if(this.screen==='Pinned messages'){this.pinnedError=(error as Error).message;return;}
      throw error as Error;
    }
  }
  private async jumpToPinnedMessage(eventId:string):Promise<void>{
    this.pinnedError='';
    try{
      if(!this.messages.some((event:TimelineMessage)=>event.eventId===eventId)){
        await this.client.focusTimelineEvent(eventId);
        this.focusedTimeline=true;this.timelineSnapshot='';this.timelineStart=false;
      }
      this.followTail=false;this.pendingPinnedFocus=eventId;this.screen='Conversation';
      await this.readTimeline();
    }catch(error){
      if(this.screen==='Pinned messages')this.pinnedError=(error as Error).message;
      else throw error as Error;
    }
  }
  private async returnToLiveTimeline():Promise<void>{
    await this.client.closeFocusedTimeline();
    this.focusedTimeline=false;this.focusedEventId='';this.pendingPinnedFocus='';
    this.timelineSnapshot='';this.timelineStart=false;this.followTail=true;
    await this.readTimeline();
  }
  private pinnedFeaturePath():string{return this.directory()+'/feature.pinnedEvents';}
  private pinnedSourcePath():string{return this.directory()+'/feature.viewMessageSource';}
  private slidingSyncPreferencePath(): string { return this.directory() + '/feature.simplifiedSlidingSync'; }
  private configuredSlidingSync(): boolean | undefined {
    const path = this.slidingSyncPreferencePath();
    if (!fs.accessSync(path)) return undefined;
    const preference = fs.readTextSync(path);
    if (preference === '1') return true;
    if (preference === '0') return false;
    return undefined;
  }
  private async changeSlidingSyncPreference(enabled: boolean): Promise<void> {
    if (enabled === this.simplifiedSlidingSync) return;
    this.writeFeaturePreference(this.slidingSyncPreferencePath(), enabled);
    this.simplifiedSlidingSync = enabled;
    await this.signOut();
  }
  private async setPinnedFeature(enabled:boolean):Promise<void>{
    this.writeFeaturePreference(this.pinnedFeaturePath(),enabled);
    this.pinnedEnabled=enabled;
  }
  private writeFeaturePreference(path:string,enabled:boolean):void{
    const temporary = path + '.tmp';
    const file=fs.openSync(temporary,fs.OpenMode.CREATE|fs.OpenMode.READ_WRITE|fs.OpenMode.TRUNC);
    try{fs.writeSync(file.fd,enabled?'1':'0');fs.fsyncSync(file.fd);}finally{fs.closeSync(file);}
    fs.renameSync(temporary, path);
  }
  private async showPinnedSource(eventId:string):Promise<void>{
    try{
      this.pinnedSource=await this.client.pinnedEventSource(eventId);
      this.pinnedSourceEventId=eventId;this.screen='Pinned message source';
    }catch(error){this.pinnedError=(error as Error).message;}
  }
  private async removePinnedMessage(eventId:string):Promise<void>{
    try{
      if(!await this.client.redactPinnedEvent(eventId))throw new Error('The message could not be removed');
      await this.readPinnedEvents();
    }catch(error){this.pinnedError=(error as Error).message;}
  }
  private openPinnedActions(event:TimelineMessage):void{
    const sheets:SheetInfo[]=[];
    if(event.message)sheets.push({title:'Forward',action:()=>{
      this.pinnedForwardEventId=event.eventId;this.pinnedForwardTargets=[];this.pinnedError='';this.screen='Forward pinned message';
      this.readRooms();
    }});
    if(this.pinnedSourceEnabled)sheets.push({title:'View source',action:()=>{this.action(()=>this.showPinnedSource(event.eventId));}});
    if(event.message&&(event.own?this.canRedactPinnedOwn:this.canRedactPinnedOther)){
      sheets.push({title:'Remove message',action:()=>{AlertDialog.show({
        title:'Remove this message?',message:'This removes the message for everyone in the room.',
        primaryButton:{value:'Cancel',action:()=>{}},
        secondaryButton:{value:'Remove',action:()=>{this.action(()=>this.removePinnedMessage(event.eventId));}}
      });}});
    }
    if(sheets.length)ActionSheet.show({title:'Pinned message',message:event.body,sheets:sheets});
  }
  private selectPinnedForwardTarget(id:string):void{
    const selected=this.pinnedForwardTargets;
    this.pinnedForwardTargets=selected.includes(id)?selected.filter((target:string)=>target!==id):[...selected,id];
  }
  private async forwardPinnedMessage():Promise<void>{
    const failed:string[]=[];
    for(const id of this.pinnedForwardTargets){
      try{await this.client.forwardPinnedEvent(this.pinnedForwardEventId,id);}catch(_error){failed.push(id);}
    }
    this.pinnedForwardTargets=failed;
    if(failed.length){this.pinnedError='Could not forward to '+failed.length+' selected chat(s). Retry to send to those chats.';return;}
    this.pinnedForwardEventId='';this.pinnedError='';this.screen='Pinned messages';
  }
  private queueMediaDownloads():void{
    for(const event of this.messages){
      if((event.msgtype!=='image'&&event.msgtype!=='file'&&event.msgtype!=='audio')||event.localPath||this.mediaLoading.has(event.id))continue;
      if(!event.mediaSource&&!event.id)continue;
      this.mediaLoading.add(event.id);
      this.openMedia(event).catch((error:Error)=>{this.timelineError=error.message;}).finally(()=>{this.mediaLoading.delete(event.id);});
    }
  }
  private async closeConversation():Promise<void>{
    if(this.timelineTimer>=0){clearInterval(this.timelineTimer);this.timelineTimer=-1;}
    this.receiptTimeline++;this.visibleReceiptEvent='';this.visibleReceiptItem='';
    await this.client.closeTimeline();this.clearPinnedRoom();this.screen='Room details';
    this.typingUsers=[];this.typingUntil=0;this.typingSentAt=0;
    this.clearPresenceLabels();
    await this.refreshRoomReadState(this.room.id);
  }
  private async sendMessage():Promise<void>{
    this.composeController.stopEditing();
    this.typingUntil=0;this.refreshTypingNotice();
    const text=this.messageText,edited=this.composeMode==='Edit'?this.composeTarget:'';
    if(this.composeMode==='Edit')await this.client.editMessage(this.composeTarget,text);else if(this.composeMode==='Reply')await this.client.replyMessage(this.composeTarget,text);else await this.client.sendMessage(text);
    this.messageText='';this.composeMode='';this.composeTarget='';this.followTail=true;await this.readTimeline();
    setTimeout(():void=>{const index=this.messages.findIndex((event:MatrixEvent)=>event.eventId===edited);if(edited&&index>=0)this.timelineScroller.scrollToIndex(index,false,ScrollAlign.CENTER);else this.timelineScroller.scrollEdge(Edge.Bottom);},100);
  }
  private ensureDirectory(path:string):void{
    if(!fs.accessSync(path))fs.mkdirSync(path);
  }
  private writeBytes(path:string,bytes:Uint8Array):void{
    const file=fs.openSync(path,fs.OpenMode.CREATE|fs.OpenMode.READ_WRITE|fs.OpenMode.TRUNC);
    try{
      const copy=bytes.buffer.slice(bytes.byteOffset,bytes.byteOffset+bytes.byteLength);
      fs.writeSync(file.fd,copy);fs.fsyncSync(file.fd);
    }finally{fs.closeSync(file);}
  }
  private async attachDocument():Promise<void>{
    this.composeController.stopEditing();
    const context=getContext(this) as common.UIAbilityContext;
    const selected=await MediaSelection.document(context);
    if(!selected)return;
    try {await this.client.sendFile(selected.path,selected.mime,selected.size);this.followTail=true;await this.readTimeline();}
    finally {MediaSelection.discard(context,selected);}
  }
  private async attachImage():Promise<void>{
    this.composeController.stopEditing();
    const context=getContext(this) as common.UIAbilityContext;
    const selected=await MediaSelection.picture(context);
    if(!selected)return;
    try {await this.client.sendImage(selected.path,selected.mime,selected.width,selected.height,selected.size,'');this.followTail=true;await this.readTimeline();}
    finally {MediaSelection.discard(context,selected);}
  }
  private async sendTestImage():Promise<void>{
    this.composeController.stopEditing();
    // Minimal valid 2x2 PNG kept in app-private storage for SDK send_image(url=...).
    const png=new Uint8Array([137,80,78,71,13,10,26,10,0,0,0,13,73,72,68,82,0,0,0,2,0,0,0,2,8,2,0,0,0,253,212,154,115,0,0,0,18,73,68,65,84,8,215,99,248,207,192,192,240,95,200,32,196,128,4,0,15,166,2,254,196,116,126,144,0,0,0,0,73,69,78,68,174,66,96,130]);
    const directory=this.directory()+'/matrix-media';
    this.ensureDirectory(directory);
    const path=directory+'/native-test.png';
    this.writeBytes(path,png);
    await this.client.sendImage(path,'image/png',2,2,png.length,'native-test.png');
    this.followTail=true;await this.readTimeline();
    setTimeout(():void=>{this.timelineScroller.scrollEdge(Edge.Bottom);},100);
  }
  private async sendTestFile():Promise<void>{
    this.composeController.stopEditing();
    // Plaintext fixture in app-private storage for SDK send_file(url=...); room events stay Megolm ciphertext.
    const bytes=new Uint8Array([110,97,116,105,118,101,45,102,105,108,101,45,118,49,10]);
    const directory=this.directory()+'/matrix-media';
    this.ensureDirectory(directory);
    const path=directory+'/native-test.txt';
    this.writeBytes(path,bytes);
    this.notice='Sending file…';
    try{
      await this.client.sendFile(path,'application/octet-stream',bytes.length);
      this.notice='File send finished';
    }catch(error){
      this.notice='File send failed';
      throw error as Error;
    }
    this.followTail=true;await this.readTimeline();
    setTimeout(():void=>{this.timelineScroller.scrollEdge(Edge.Bottom);},100);
  }
  private async sendTestVoice():Promise<void>{
    this.composeController.stopEditing();
    // Minimal mono 8 kHz PCM WAV (44-byte header + 8 silence samples) for send_voice_message.
    const bytes=new Uint8Array([
      82,73,70,70,60,0,0,0,87,65,86,69,102,109,116,32,16,0,0,0,1,0,1,0,64,31,0,0,128,62,0,0,2,0,16,0,100,97,116,97,16,0,0,0,
      0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
    ]);
    const directory=this.directory()+'/matrix-media';
    this.ensureDirectory(directory);
    const path=directory+'/native-voice.wav';
    this.writeBytes(path,bytes);
    this.notice='Sending voice…';
    try{
      await this.client.sendVoiceMessage(path,'audio/wav',1,bytes.length);
      this.notice='Voice send finished';
    }catch(error){
      this.notice='Voice send failed';
      throw error as Error;
    }
    this.followTail=true;await this.readTimeline();
    setTimeout(():void=>{this.timelineScroller.scrollEdge(Edge.Bottom);},100);
  }
  private async sendTestRichText():Promise<void>{
    this.composeController.stopEditing();
    // Explicit HTML via message_event_content_from_html (same path as Android htmlBody).
    const body='Native rich text v1';
    const html='<p><strong>Native rich text v1</strong> with <em>emphasis</em></p>';
    this.notice='Sending rich text…';
    try{
      await this.client.sendHtml(body,html);
      this.notice='Rich text send finished';
    }catch(error){
      this.notice='Rich text send failed';
      throw error as Error;
    }
    this.followTail=true;await this.readTimeline();
    setTimeout(():void=>{this.timelineScroller.scrollEdge(Edge.Bottom);},100);
  }
  private async openMedia(event:TimelineMessage):Promise<void>{
    if(event.localPath||(!event.mediaSource&&!event.id))return;
    const directory=this.directory()+'/matrix-media-cache';
    this.ensureDirectory(directory);
    try{
      // Match Element Android: Client.getMediaFile with cached MediaSource Arc / from_json.
      const mime=event.msgtype==='file'?'application/octet-stream':(event.msgtype==='audio'?'audio/wav':'image/png');
      const fallback=event.msgtype==='file'?'native-test.txt':(event.msgtype==='audio'?'native-voice.wav':'native-test.png');
      const path=await this.client.getMediaFile(event.id,event.mediaSource,mime,directory,event.body||fallback,event.eventId);
      let size=0;
      try{size=fs.statSync(path).size;}catch(_error){size=0;}
      if(size<1)throw new Error('Downloaded media file is empty');
      event.mediaError='';event.mediaBytes=size;event.localPath=path;this.mediaEpoch=this.mediaEpoch+1;
    }catch(error){
      event.mediaError=(error as Error).message;this.mediaEpoch=this.mediaEpoch+1;throw error as Error;
    }
  }
  private messageActions(event:MatrixEvent):void{
    this.composeController.stopEditing();
    const sheets:SheetInfo[]=[];
    if(event.eventId&&event.canReply)sheets.push({title:'Reply',action:()=>{this.composeMode='Reply';this.composeTarget=event.eventId;}});
    if(event.eventId&&event.editable)sheets.push({title:'Edit',action:()=>{this.composeMode='Edit';this.composeTarget=event.eventId;this.messageText=event.body;}});
    if(event.eventId)sheets.push({title:'React 👍',action:()=>{this.action(async()=>{await this.client.reactMessage(event.eventId,'👍');await this.readTimeline();});}});
    if(this.pinnedEnabled&&this.canPinEvents&&event.eventId&&event.message){
      const pinned=this.pinnedEvents.some((item:MatrixEvent)=>item.eventId===event.eventId);
      sheets.push({title:pinned?'Unpin':'Pin',action:()=>{this.action(()=>this.setMessagePinned(event.eventId,!pinned));}});
    }
    if(event.eventId&&event.own)sheets.push({title:'Remove message',action:()=>{AlertDialog.show({title:'Remove this message?',message:'This removes the message for everyone in the room.',primaryButton:{value:'Cancel',action:()=>{}},secondaryButton:{value:'Remove',action:()=>{this.action(async()=>{await this.client.redactMessage(event.eventId);await this.readTimeline();});}}});}});
    if(event.sendState===2&&event.sendRetryable)sheets.push({title:'Retry sending',action:()=>{this.action(async()=>{await this.client.retryMessages();await this.readTimeline();});}});
    if(sheets.length)ActionSheet.show({title:'Message',message:event.body,sheets:sheets});
  }
  aboutToDisappear(): void { OidcRedirect.subscribe(undefined);this.queuedOidcRedirect='';if (this.refreshTimer >= 0) clearInterval(this.refreshTimer);if(this.timelineTimer>=0)clearInterval(this.timelineTimer); this.client.close(); }
  aboutToAppear(): void {
    OidcRedirect.subscribe((uri:string):void=>this.acceptOidcRedirect(uri));
    this.getUIContext().setKeyboardAvoidMode(KeyboardAvoidMode.RESIZE);
    const path = this.directory() + '/homeserver.txt';
    if (fs.accessSync(path)) { this.server = fs.readTextSync(path); this.action(async () => this.connect()); }
  }
  onBackPress(): boolean {
    if (this.busy) return true;
    if(this.profileAvatarExpanded){this.profileAvatarExpanded=false;return true;}
    if(this.profileId){this.closeMemberProfile();return true;}
    if(this.receiptDetails.length){this.receiptDetails=[];return true;}
    if(this.screen==='Forward pinned message'||this.screen==='Pinned message source'){this.closePinnedActionScreen();return true;}
    if(this.screen==='Deactivate account'){this.closeDeactivation();return true;}
    if(this.screen==='Pinned messages'){this.action(()=>this.closePinnedMessages());return true;}
    if(this.screen==='Conversation'){this.action(()=>this.closeConversation());return true;}
    if (this.screen === 'Sign in') { this.action(()=>this.changeHomeserver());return true; }
    if(this.screen==='Members'){this.screen='Room details';return true;}
    if (['Room details','New room','Join room','Security','Notifications','Settings'].includes(this.screen)){this.screen='Rooms';return true;}
    return false;
  }
  @Builder private receiptDetailsView():void{
    Column({space:12}){
      Row({space:12}){
        Button('Back').id('receipt-details-back').onClick(()=>this.receiptDetails=[])
        Text('Seen by').id('receipt-details-title').fontSize(24)
      }.width('100%')
      List({space:12}){
        ForEach(this.receiptDetails,(receipt:MatrixReadReceipt)=>{
          ListItem(){
            Row({space:12}){
              Column({space:4}){
                Text(this.presenceName(receipt.userId)).id('receipt-reader-'+receipt.userId).fontSize(16)
                Text(receipt.userId).fontSize(12).fontColor('#555555')
              }.alignItems(HorizontalAlign.Start).layoutWeight(1)
              if(receipt.timestamp>0){Text(new Date(receipt.timestamp).toLocaleString()).id('receipt-time-'+receipt.userId).fontSize(12)}
            }.width('100%').onClick(()=>this.action(()=>this.openMemberProfile(receipt.userId)))
          }
        },(receipt:MatrixReadReceipt)=>receipt.userId)
      }.width('100%').layoutWeight(1)
    }.padding(16).width('100%').height('100%')
  }
  @Builder private memberProfileView():void{
    Scroll(){
      Column({space:14}){
        Button('Back').id('member-profile-back').enabled(!this.busy).onClick(()=>{
          if(this.profileAvatarExpanded)this.profileAvatarExpanded=false;else this.closeMemberProfile();
        })
        if(this.profileAvatarPath){
          Image('file://'+this.profileAvatarPath).id('member-profile-avatar')
            .width(this.profileAvatarExpanded?'100%':88).height(this.profileAvatarExpanded?420:88)
            .objectFit(this.profileAvatarExpanded?ImageFit.Contain:ImageFit.Cover)
            .onClick(()=>this.profileAvatarExpanded=!this.profileAvatarExpanded)
        }
        Text(this.memberProfile?.name||this.profileId).id('member-profile-title').fontSize(26)
        Text(this.profileId).id('member-profile-id').copyOption(CopyOptions.LocalDevice)
        if(this.profileId!==this.account){
          Button('Message').id('member-profile-message').enabled(!this.busy).onClick(()=>this.action(()=>this.openProfileDirectRoom()))
          if(this.profileBlocked!==null){
            Button(this.profileBlocked?'Unblock user':'Block user').id('member-profile-block').enabled(!this.busy).onClick(()=>this.confirmProfileBlock())
          }
        }
        Button(this.profileLinkCopied?'Profile link copied':'Copy profile link').id('member-profile-copy-link')
          .enabled(!this.busy).onClick(()=>this.action(()=>this.copyMemberProfile()))
        if(this.error){
          Text(this.error).id('member-profile-error').fontColor('#b3261e')
          Button('Retry').enabled(!this.busy).onClick(()=>this.action(()=>this.refreshMemberProfile()))
        }
      }.alignItems(HorizontalAlign.Start).width('100%').padding(16)
    }.width('100%').height('100%')
  }
  @Builder private conversationView():void{
    Column({space:8}){
      Text(this.room.name||this.room.id).id('timeline-title').fontSize(24).maxLines(1)
      Text(this.room.encrypted?'End-to-end encrypted':'Not encrypted').fontSize(12)
      Row({space:8}){
        Button('Room details').id('timeline-details').enabled(!this.busy).onClick(()=>this.action(()=>this.closeConversation()))
        Button(this.timelineStart?'Beginning':'Load earlier').id('timeline-older').enabled(!this.busy&&!this.timelineStart).onClick(()=>this.action(async()=>{this.timelineStart=this.focusedTimeline?await this.client.paginateFocused():await this.client.paginate();await this.readTimeline();}))
        if(this.focusedTimeline){Button('Latest').id('timeline-live').enabled(!this.busy).onClick(()=>this.action(()=>this.returnToLiveTimeline()))}
      }
      if(this.pinnedEnabled&&this.pinnedEvents.length>0){
        Row({space:8}){
          Column({space:3}){
            Text('Pinned message '+(this.pinnedBannerIndex+1)+' of '+this.pinnedEvents.length).fontSize(12)
            Text(this.pinnedEvents[this.pinnedBannerIndex]?.body||'Message unavailable').maxLines(1).textOverflow({overflow:TextOverflow.Ellipsis})
          }.alignItems(HorizontalAlign.Start).layoutWeight(1).onClick(()=>this.action(()=>this.openBannerMessage()))
           .id('pinned-banner-preview').accessibilityGroup(true)
          Button('View all').id('pinned-banner').enabled(!this.busy).onClick(()=>this.action(()=>this.openPinnedMessages()))
        }.width('100%')
      }
      List({space:8,scroller:this.timelineScroller}){
        ForEach(this.messages,(event:TimelineMessage)=>{
          ListItem(){TimelineRow({event:event,busy:this.busy,showReceipts:this.sharePresence,focused:!!this.focusedEventId&&event.eventId===this.focusedEventId,onActions:(item:MatrixEvent):void=>this.messageActions(item),onReaction:(id:string,key:string):void=>{this.action(async()=>{await this.client.reactMessage(id,key);await this.readTimeline();});},onOpenMedia:(item:TimelineMessage):void=>{this.action(async()=>{await this.openMedia(item);});},onOpenReceipts:(item:TimelineMessage):void=>{if(this.sharePresence)this.receiptDetails=this.visibleReceipts(item);},onOpenSender:(id:string):void=>{this.action(()=>this.openMemberProfile(id));}})}
        },(event:TimelineMessage)=>event.id)
      }.id('timeline-list').layoutWeight(1).width('100%').onScrollIndex((first:number,last:number):void=>this.timelineViewportChanged(first,last))
      if(this.timelineError){Text(this.timelineError).id('timeline-error').fontColor('#b3261e')}
      if(this.error){Text(this.error).id('conversation-error').fontColor('#b3261e')}
      if(this.composeMode){Row({space:12}){Text(this.composeMode+' message').id('compose-mode');Button('Cancel').id('compose-cancel').onClick(()=>{this.composeMode='';this.composeTarget='';this.messageText='';})}}
      if(this.sharePresence&&this.typingText){
        Text(this.typingText).id('room-typing').fontSize(12).maxLines(2)
      }
      TextArea({text:this.messageText,placeholder:'Message',controller:this.composeController}).id('message-input').height(80)
        .onChange((value:string)=>this.draftChanged(value)).onBlur(()=>{this.typingUntil=0;this.refreshTypingNotice();})
      Row({space:8}){
        Button('Send').id('message-send').enabled(!this.busy&&!!this.messageText.trim()).onClick(()=>this.action(()=>this.sendMessage()))
        Button('Image').id('message-attach-image').enabled(!this.busy).onClick(()=>this.action(()=>this.attachImage()))
        Button('File').id('message-attach-file').enabled(!this.busy).onClick(()=>this.action(()=>this.attachDocument()))
        Button('Send rich').id('message-send-rich').enabled(!this.busy&&!this.composeMode).onClick(()=>this.action(()=>this.sendTestRichText()))
        Button('Send image').id('message-send-image').enabled(!this.busy&&!this.composeMode).onClick(()=>this.action(()=>this.sendTestImage()))
        Button('Send file').id('message-send-file').enabled(!this.busy&&!this.composeMode).onClick(()=>this.action(()=>this.sendTestFile()))
        Button('Send voice').id('message-send-voice').enabled(!this.busy&&!this.composeMode).onClick(()=>this.action(()=>this.sendTestVoice()))
      }
    }.padding(16).width('100%').height('100%')
  }
  @Builder private pinnedMessagesView():void{
    Column({space:12}){
      Row({space:12}){
        Button('Back').id('pinned-back').enabled(!this.busy).onClick(()=>this.action(()=>this.closePinnedMessages()))
        Text('Pinned messages').id('pinned-title').fontSize(24)
      }
      if(this.pinnedStatus==='idle'||this.pinnedStatus==='loading'){
        LoadingProgress().id('pinned-loading').width(36).height(36)
      }else if(this.pinnedStatus==='failed'){
        Text('Could not load pinned messages').id('pinned-load-failed')
        Button('Retry').id('pinned-retry').enabled(!this.busy).onClick(()=>this.action(async()=>{this.pinnedError='';await this.readPinnedEvents(true);}))
      }else if(this.pinnedEvents.length===0){
        Text('No pinned messages').id('pinned-empty')
      }else{
        List({space:8}){
          ForEach(this.pinnedEvents.slice(0,this.pinnedVisibleCount),(event:TimelineMessage)=>{
            ListItem(){
              Column({space:6}){
                TimelineRow({event:event,busy:this.busy,pinnedRow:true,onOpenMedia:(item:TimelineMessage):void=>{this.action(()=>this.openMedia(item));}})
                Row({space:8}){
                  Button('View in timeline').id('pinned-jump-'+event.id).enabled(!this.busy&&!!event.eventId).onClick(()=>this.action(()=>this.jumpToPinnedMessage(event.eventId)))
                  if(this.canPinEvents&&event.eventId){
                    Button('Unpin').id('pinned-unpin-'+event.id).enabled(!this.busy).onClick(()=>this.action(()=>this.setMessagePinned(event.eventId,false)))
                  }
                  if(event.eventId&&(event.message||this.pinnedSourceEnabled)){
                    Button('More').id('pinned-actions-'+event.id).enabled(!this.busy).onClick(()=>this.openPinnedActions(event))
                  }
                }
              }.width('100%').alignItems(HorizontalAlign.Start)
            }
          },(event:TimelineMessage)=>event.eventId||event.id)
        }.layoutWeight(1).width('100%').id('pinned-list')
        if(this.pinnedVisibleCount<this.pinnedEvents.length){
          Button('Load more').id('pinned-more').onClick(()=>this.pinnedVisibleCount+=20)
        }
      }
      if(this.pinnedError){Text(this.pinnedError).id('pinned-error').fontColor('#b3261e')}
    }.padding(16).width('100%').height('100%').alignItems(HorizontalAlign.Start)
  }
  private closePinnedActionScreen():void{
    this.pinnedSource=null;this.pinnedSourceEventId='';this.pinnedForwardEventId='';this.pinnedForwardTargets=[];
    this.pinnedError='';this.screen='Pinned messages';
  }
  @Builder
  private pinnedForwardView(){
    Column({space:16}){
      Text('Forward message').id('pinned-forward-title').fontSize(24)
      Scroll(){
        Column({space:12}){
          ForEach(this.rooms.filter((room:MatrixRoom)=>room.membership===2),(room:MatrixRoom)=>{
            Button((this.pinnedForwardTargets.includes(room.id)?'✓ ':'')+(room.name||room.id)).id('pinned-forward-room-'+room.id)
              .enabled(!this.busy).onClick(()=>this.selectPinnedForwardTarget(room.id))
          },(room:MatrixRoom)=>room.id)
        }.width('100%')
      }.layoutWeight(1).width('100%')
      if(this.pinnedError){Text(this.pinnedError).id('pinned-forward-error').fontColor('#b3261e')}
      Row({space:12}){
        Button('Back').id('pinned-forward-back').enabled(!this.busy).onClick(()=>this.closePinnedActionScreen())
        Button('Forward').id('pinned-forward-send').enabled(this.pinnedForwardTargets.length>0&&!this.busy).onClick(()=>this.action(()=>this.forwardPinnedMessage()))
      }
    }.padding(16).width('100%').height('100%')
  }
  private applyExBenchResult(res: ElementBenchActionResult): void {
    this.exBenchStatus = res.taskKey + ':' + res.statusTag;
    this.exBenchSummary = res.summary;
  }
  @Builder private exBenchView(): void {
    Column({ space: 10 }) {
      Row({ space: 10 }) {
        Button('Back').id('ex-bench-back').onClick(() => { this.screen = 'Welcome'; })
        Text('Element X Migration Bench').id('ex-bench-title').fontSize(20).fontWeight(FontWeight.Bold)
      }
      Text(this.exBenchStatus).id('ex-bench-status').fontSize(14).fontColor('#0a695b')
      Text(this.exBenchSummary).id('ex-bench-summary').fontSize(13).fontColor('#222222')
      Scroll() {
        Column({ space: 8 }) {
          Button('Run ex01 User Status').id('ex01-bench-run').onClick(() => this.applyExBenchResult(runExUserStatusBench()))
          Button('Run ex02 Gallery Messages').id('ex02-bench-run').onClick(() => this.applyExBenchResult(runExGalleryMessagesBench()))
          Button('Run ex03 Timeline Protection').id('ex03-bench-run').onClick(() => this.applyExBenchResult(runExTimelineProtectionBench()))
          Button('Run ex04 Live Location').id('ex04-bench-run').onClick(() => this.applyExBenchResult(runExLiveLocationBench()))
          Button('Run ex06 Multi Select Polls').id('ex06-bench-run').onClick(() => this.applyExBenchResult(runExMultiSelectPollsBench()))
          Button('Run ex07 Recent Search').id('ex07-bench-run').onClick(() => this.applyExBenchResult(runExRecentSearchBench()))
          Button('Run ex08 Threads').id('ex08-bench-run').onClick(() => this.applyExBenchResult(runExThreadsBench()))
          Button('Run ex09 Spaces Lifecycle').id('ex09-bench-run').onClick(() => this.applyExBenchResult(runExSpacesLifecycleBench()))
          Button('Run ex10 Media Quality').id('ex10-bench-run').onClick(() => this.applyExBenchResult(runExMediaUploadQualityBench()))
          Button('Run ex11 Room Upgrade').id('ex11-bench-run').onClick(() => this.applyExBenchResult(runExRoomUpgradeNavBench()))
          Button('Run ex12 Report Room').id('ex12-bench-run').onClick(() => this.applyExBenchResult(runExReportRoomBench()))
          Button('Run ex13 User Verify').id('ex13-bench-run').onClick(() => this.applyExBenchResult(runExUserVerificationBench()))
          Button('Run ex14 Join By Address').id('ex14-bench-run').onClick(() => this.applyExBenchResult(runExJoinRoomByAddressBench()))
        }.width('100%').alignItems(HorizontalAlign.Start)
      }.layoutWeight(1).width('100%')
    }.padding(16).width('100%').height('100%').alignItems(HorizontalAlign.Start)
  }
  build() {
    Column(){
    if(this.profileId){
      this.memberProfileView()
    }else if(this.screen==='Bench'){
      this.exBenchView()
    }else if(this.screen==='Conversation'){
      if(this.receiptDetails.length){this.receiptDetailsView()}else{this.conversationView()}
    }else if(this.screen==='Pinned messages'){this.pinnedMessagesView()}else if(this.screen==='Forward pinned message'){this.pinnedForwardView()}else{
    Scroll() {
    Column({ space:18 }) {
      Text('Element X').fontSize(36).fontWeight(FontWeight.Bold)
      if(this.notice){Text(this.notice).id('client-notice')}
      if(this.screen==='Pinned message source'){
        Button('Back').id('pinned-source-back').onClick(()=>this.closePinnedActionScreen())
        Text('Debug event info').id('pinned-source-title').fontSize(24)
        Text('Event ID').fontSize(16)
        Text(this.pinnedSourceEventId).copyOption(CopyOptions.LocalDevice)
        Text('Model').fontSize(16)
        Text(this.pinnedSource?.model||'').id('pinned-source-model').copyOption(CopyOptions.LocalDevice)
        if(this.pinnedSource?.originalJson){Text('Original JSON').fontSize(16);Text(this.pinnedSource.originalJson).id('pinned-source-original').copyOption(CopyOptions.LocalDevice)}
        if(this.pinnedSource?.latestEditJson){Text('Latest edited JSON').fontSize(16);Text(this.pinnedSource.latestEditJson).id('pinned-source-edited').copyOption(CopyOptions.LocalDevice)}
      } else if (this.screen === 'Welcome') {
        Text('Secure conversations on Matrix').fontSize(20)
        if (this.oidcLogoutUrl) {
          Button('Finish sign-out in browser').id('oidc-logout-retry').enabled(!this.busy)
            .onClick(() => this.action(() => this.openBrowserSignOut()))
        }
        TextInput({ text:this.server, placeholder:'Homeserver address' }).id('homeserver-address').onChange((value:string) => this.server = value)
        Button('Continue').id('homeserver-next').enabled(!this.busy).onClick(() => this.action(async () => this.connect()))
        Button('Migration bench').id('ex-bench-open').onClick(() => { this.screen = 'Bench'; })
      } else if (this.screen === 'Sign in') {
        Text('Sign in').id('login-title').fontSize(28)
        Text(this.server).id('login-server')
        if (this.passwordSupported) {
          TextInput({ text:this.username, placeholder:'Username' }).id('login-username').onChange((value:string) => this.username = value)
          TextInput({ text:this.password, placeholder:'Password' }).id('login-password').type(InputType.Password).onChange((value:string) => this.password = value)
          Button('Sign in').id('login-submit').enabled(!this.busy && !this.oidcLoginPending && !!this.username.trim() && !!this.password).onClick(() => this.action(async () => this.signIn()))
        } else if(!this.oidcSupported) { Text('Password sign-in is unavailable on this homeserver.').id('login-alternative') }
        if(this.oidcSupported){
          if(this.oidcLoginPending){
            Button('Cancel browser sign-in').id('oidc-login-cancel').enabled(!this.busy).onClick(()=>this.action(()=>this.cancelBrowserSignIn()))
          }else{
            Button('Sign in with browser').id('oidc-login-start').enabled(!this.busy).onClick(()=>this.action(()=>this.startBrowserSignIn()))
          }
        }
        Button('Change homeserver').id('homeserver-change').enabled(!this.busy).onClick(()=>this.action(()=>this.changeHomeserver()))
      } else if(this.screen==='New room') {
        Text('Create a room').fontSize(28)
        Text('Only invited people can join. Messages are end-to-end encrypted.')
        TextInput({text:this.roomName,placeholder:'Room name'}).id('new-room-name').onChange((value:string)=>this.roomName=value)
        TextArea({text:this.roomTopic,placeholder:'Topic (optional)'}).id('new-room-topic').onChange((value:string)=>this.roomTopic=value)
        Button('Create room').id('create-room-submit').enabled(!this.busy&&!!this.roomName.trim()).onClick(()=>this.action(()=>this.newRoom()))
        Button('Back to chats').enabled(!this.busy).onClick(()=>this.screen='Rooms')
      } else if(this.screen==='Join room') {
        Text('Join a room').fontSize(28)
        TextInput({text:this.roomTarget,placeholder:'#alias:server or !room:server'}).id('join-room-target').onChange((value:string)=>this.roomTarget=value)
        Button('Join').id('join-room-submit').enabled(!this.busy&&!!this.roomTarget.trim()).onClick(()=>this.action(()=>this.joinRoom()))
        Button('Back to chats').enabled(!this.busy).onClick(()=>this.screen='Rooms')
      } else if(this.screen==='Members') {
        Text('People in '+(this.room.name||this.room.id)).id('members-title').fontSize(25)
        if (this.error) { Text(this.error).id('members-operation-error').fontColor('#b00020') }
        TextInput({text:this.memberQuery,placeholder:'Search people'}).id('members-search').onChange((value:string)=>this.memberQuery=value)
        Button('Refresh people').id('members-refresh').enabled(!this.busy).onClick(()=>this.action(()=>this.loadMembers()))
        if(this.canKick||this.canBan){TextInput({text:this.memberReason,placeholder:'Reason (optional)'}).id('member-reason').onChange((value:string)=>this.memberReason=value)}
        ForEach(this.members.filter((member:MatrixMember)=>(member.name+' '+member.id).toLowerCase().includes(this.memberQuery.toLowerCase())),(member:MatrixMember)=>{
          Column({space:6}){
            Text(member.name||member.id).fontSize(19)
            Text(member.id).fontSize(13).copyOption(CopyOptions.LocalDevice)
            Text(['','Banned','Invited','Joined','Requested to join','Left'][member.membership]||'Unknown membership').id('member-state-'+member.id)
            Text((member.roleName||['','Administrator','Moderator','Member'][member.role]||'Member')+' · '+(member.powerInfinite?'Infinite':String(member.power))).id('member-role-'+member.id).fontSize(13)
            if(member.ignored){Text('Ignored')}
            Button('View profile').id('member-view-profile-'+member.id).enabled(!this.busy)
              .onClick(()=>this.action(()=>this.openMemberProfile(member.id)))
            if(this.canModerate(member)){
              if(this.canKick&&[2,3,4].includes(member.membership)){Button('Remove').id('member-kick-'+member.id).enabled(!this.busy).onClick(()=>this.moderate(member,'kickMember','Remove'))}
              if(this.canBan&&member.membership!==1){Button('Ban').id('member-ban-'+member.id).enabled(!this.busy).onClick(()=>this.moderate(member,'banMember','Ban'))}
              if(this.canBan&&member.membership===1){Button('Unban').id('member-unban-'+member.id).enabled(!this.busy).onClick(()=>this.moderate(member,'unbanMember','Unban'))}
            }
          }.id('member-'+member.id).width('100%').alignItems(HorizontalAlign.Start).padding(12)
        },(member:MatrixMember)=>JSON.stringify(member))
        Button('Room details').id('members-back').enabled(!this.busy).onClick(()=>this.screen='Room details')
      } else if(this.screen==='Security') {
        Text('Security').id('security-title').fontSize(28)
        Text('Cross-signing and recovery for encrypted chats.').fontSize(14)
        Text('Recovery: '+(this.recoveryState||'…')).id('recovery-state').fontSize(16)
        Text('Verification: '+(this.verificationState||'…')).id('verification-state').fontSize(16)
        Text('Backup: '+(this.backupState||'…')).id('backup-state').fontSize(16)
        Text('Last device: '+(this.isLastDevice?'yes':'no')).id('security-last-device').fontSize(14)
        Text(this.sessionDeviceId||'Device id unavailable').id('session-device-id').fontSize(12).copyOption(CopyOptions.LocalDevice)
        Text(this.deviceFingerprint||'Device fingerprint unavailable').id('device-fingerprint').fontSize(12).copyOption(CopyOptions.LocalDevice)
        Text(this.identityKey||'Identity key unavailable').id('device-identity-key').fontSize(12).copyOption(CopyOptions.LocalDevice)
        Button('Refresh status').id('security-refresh').enabled(!this.busy).onClick(()=>this.action(()=>this.refreshEncryption()))
        if(this.deviceVerificationError){ Text(this.deviceVerificationError).id('device-verification-error') }
        if(this.deviceVerification){
          if(this.deviceVerification.incoming){
            Text('Verification request from '+this.deviceVerification.incoming.deviceId).id('device-verification-incoming')
            Row({space:8}){
              Button('Accept request').id('device-verification-accept').enabled(!this.busy)
                .onClick(()=>this.action(()=>this.verifyDevice('acceptDeviceVerification')))
              Button('Decline request').id('device-verification-decline').enabled(!this.busy)
                .onClick(()=>this.action(()=>this.verifyDevice('declineIncomingVerification')))
            }
          }
          if(['idle','cancelled','done'].includes(this.deviceVerification.verification.phase)&&!this.deviceVerification.incoming){
            Button('Verify with another device').id('device-verification-request').enabled(!this.busy)
              .onClick(()=>this.action(()=>this.verifyDevice('requestDeviceVerification')))
          }
          if(this.deviceVerification.verification.phase==='requested'){
            Text('Accept the verification on your other device').id('device-verification-waiting')
          }else if(this.deviceVerification.verification.phase==='ready'){
            if(this.deviceVerification.verification.initiator){
              Button('Start emoji comparison').id('device-verification-start').enabled(!this.busy)
                .onClick(()=>this.action(()=>this.verifyDevice('startDeviceSas')))
            }else{
              Text('Start the comparison on your other device').id('device-verification-ready')
            }
          }else if(this.deviceVerification.verification.phase==='compare'){
            Text('Compare with your other device').id('device-verification-compare')
            Flex({wrap:FlexWrap.Wrap,justifyContent:FlexAlign.Center}){
              ForEach(this.deviceVerification.verification.emojis||[],(emoji:MatrixVerificationEmoji,index:number)=>{
                Text(emoji.symbol+' '+emoji.description).id('device-verification-emoji-'+String(index))
                  .width('24%').padding(8).fontSize(15).textAlign(TextAlign.Center)
              },(emoji:MatrixVerificationEmoji,index:number)=>String(index)+emoji.symbol)
            }.width('100%')
            if(this.deviceVerification.verification.decimals){
              Text(this.deviceVerification.verification.decimals.join('  ')).id('device-verification-decimals')
            }
            Row({space:8}){
              Button('They match').id('device-verification-match').enabled(!this.busy)
                .onClick(()=>this.action(()=>this.verifyDevice('approveDeviceSas')))
              Button('They do not match').id('device-verification-mismatch').enabled(!this.busy)
                .onClick(()=>this.action(()=>this.verifyDevice('declineDeviceSas')))
            }
          }else if(this.deviceVerification.verification.phase==='confirmed'){
            Text('Waiting for confirmation from the other device').id('device-verification-confirmed')
          }else if(this.deviceVerification.verification.phase==='done'){
            Text('Device verification complete').id('device-verification-done')
          }else if(this.deviceVerification.verification.phase==='cancelled'){
            Text('Device verification cancelled').id('device-verification-cancelled')
          }
          if(['requested','ready','exchanging','compare','confirmed'].includes(this.deviceVerification.verification.phase)){
            Button('Cancel verification').id('device-verification-cancel').enabled(!this.busy)
              .onClick(()=>this.action(()=>this.verifyDevice('cancelDeviceVerification')))
          }
        }
        // INCOMPLETE still allows enableRecovery: native bridge disables first, then creates a fresh recoverable backup + key.
        Button('Enable recovery').id('security-enable-recovery').enabled(!this.busy&&!this.identityResetMode&&this.recoveryState!=='ENABLED').onClick(()=>this.action(()=>this.enableRecovery()))
        if(this.recoveryKey){Text('Store this recovery key').fontSize(14);Text(this.recoveryKey).id('recovery-key').fontSize(13).copyOption(CopyOptions.LocalDevice)}
        TextInput({text:this.recoverInput,placeholder:'Recovery key'}).id('recovery-input').onChange((value:string)=>this.recoverInput=value)
        Button('Recover').id('security-recover').enabled(!this.busy&&!this.identityResetMode&&!!this.recoverInput.trim()).onClick(()=>this.action(()=>this.submitRecover()))
        if(this.identityResetAvailable&&(this.verificationState==='UNVERIFIED'||this.identityResetMode||this.identityResetMessage)){
          if(!this.identityResetMode){
            if(this.verificationState==='UNVERIFIED'){
              Button('Cannot confirm another way').id('identity-reset-open').enabled(!this.busy).onClick(()=>AlertDialog.show({
                title:'Reset encryption identity?',
                message:'This removes your current recovery key and backup. You may lose access to previous encrypted messages and need to verify your devices again.',
                primaryButton:{value:'Cancel',action:()=>{}},
                secondaryButton:{value:'Continue',action:()=>this.action(()=>this.startIdentityReset())}
              }))
            }
          }else if(this.identityResetMode==='verifying'){
            Text('Waiting for device verification').id('identity-reset-verifying')
            Button('Check verification').id('identity-reset-check').enabled(!this.busy).onClick(()=>this.action(()=>this.waitForIdentityVerification()))
          }else{
            if(this.identityResetMode==='password'){
              TextInput({text:this.identityResetPassword,placeholder:'Account password'}).type(InputType.Password).id('identity-reset-password')
                .onChange((value:string)=>{this.identityResetPassword=value;this.identityResetError='';})
            }else{
              Button('Open approval in browser').id('identity-reset-browser').enabled(!this.busy).onClick(()=>this.action(()=>this.openIdentityResetApproval()))
            }
            if(this.identityResetError){Text(this.identityResetError).id('identity-reset-error').fontColor('#b3261e')}
            Button('Finish identity reset').id('identity-reset-finish')
              .enabled(!this.busy&&(this.identityResetMode==='password'?!!this.identityResetPassword:this.identityResetBrowserOpened))
              .onClick(()=>this.action(()=>this.finishIdentityReset()))
            Button('Cancel identity reset').id('identity-reset-cancel')
              .enabled(!this.identityResetCancelling&&(!this.busy||(this.identityResetMode==='browser'&&this.identityResetWaiting)))
              .onClick(()=>{if(this.identityResetWaiting){this.cancelBrowserIdentityReset();}else{this.action(()=>this.cancelIdentityReset());}})
          }
          if(this.identityResetMessage){Text(this.identityResetMessage).id('identity-reset-result')}
        }
        Button('Back to chats').id('security-back').enabled(!this.busy&&!this.identityResetMode).onClick(()=>this.screen='Rooms')
      } else if(this.screen==='Notifications') {
        Text('Notifications').id('notifications-title').fontSize(28)
        Text('HTTP pusher registration against the homeserver (no OS push delivery).').fontSize(14)
        Text(this.pushStatus).id('push-status').fontSize(16)
        Text(this.pushKey).id('push-key').fontSize(12).copyOption(CopyOptions.LocalDevice)
        Text(this.pushAppId).id('push-app-id').fontSize(12).copyOption(CopyOptions.LocalDevice)
        Text(this.pushGateway).id('push-gateway').fontSize(12).copyOption(CopyOptions.LocalDevice)
        Button('Register pusher').id('push-register').enabled(!this.busy&&!this.pushRegistered).onClick(()=>this.action(()=>this.registerPusher()))
        Button('Unregister pusher').id('push-unregister').enabled(!this.busy&&this.pushRegistered).onClick(()=>this.action(()=>this.unregisterPusher()))
        Button('Back to chats').id('notifications-back').enabled(!this.busy).onClick(()=>this.screen='Rooms')
      } else if(this.screen==='Deactivate account') {
        Text('Deactivate account').id('deactivation-title').fontSize(28)
        Text('This permanently deactivates your account.').fontSize(14)
        TextInput({text:this.deactivationPassword,placeholder:'Account password'}).type(InputType.Password).id('deactivation-password')
          .enabled(!this.busy&&this.deactivationPhase!=='confirming').onChange((value:string)=>this.deactivationPassword=value.replace(/\n/g,''))
        Row({space:10}){
          Text('Delete all my messages')
          Toggle({type:ToggleType.Switch,isOn:this.deactivationEraseData}).id('deactivation-erase')
            .enabled(!this.busy&&this.deactivationPhase!=='confirming').onChange((value:boolean)=>this.deactivationEraseData=value)
        }
        if(this.deactivationEraseData){Text('Registered users may still see previous messages. New users may see incomplete conversations.').fontSize(14)}
        if(this.deactivationPhase==='confirming'){
          Text('Deactivate this account?').id('deactivation-confirmation')
          Row({space:10}){
            Button('Cancel').id('deactivation-cancel-confirmation').onClick(()=>this.deactivationPhase='form')
            Button('Confirm deactivation').id('deactivation-confirm').backgroundColor('#b3261e').fontColor('#ffffff')
              .onClick(()=>this.action(()=>this.submitDeactivation()))
          }
        }else if(this.deactivationPhase==='submitting'){
          LoadingProgress().id('deactivation-submitting').width(36).height(36)
        }else if(this.deactivationPhase==='failed'){
          Text('The account could not be deactivated. Check your password and try again.').id('deactivation-error').fontColor('#b3261e')
          Button('Retry').id('deactivation-retry').enabled(!!this.deactivationPassword&&!this.busy).onClick(()=>this.action(()=>this.submitDeactivation()))
        }else{
          Button('Deactivate account').id('deactivation-start').enabled(!!this.deactivationPassword&&!this.busy).onClick(()=>this.deactivationPhase='confirming')
        }
        Button('Back to settings').id('deactivation-back').enabled(!this.busy).onClick(()=>this.closeDeactivation())
      } else if(this.screen==='Settings') {
        Text('Settings').id('settings-title').fontSize(28)
        if (this.error) { Text(this.error).id('settings-operation-error').fontColor('#b00020') }
        Text('Identity, active session, and notification rules.').fontSize(14)
        Text(this.account||'Account unavailable').id('settings-user-id').fontSize(14).copyOption(CopyOptions.LocalDevice)
        Text('Active session').fontSize(14)
        Text(this.sessionDeviceId||'Device id unavailable').id('settings-device-id').fontSize(12).copyOption(CopyOptions.LocalDevice)
        Text(this.sessionDeviceId||'Session unavailable').id('settings-session-device').fontSize(12).copyOption(CopyOptions.LocalDevice)
        Text(this.accountDisplayName||'No display name').id('settings-display-name').fontSize(16)
        TextInput({text:this.displayNameInput,placeholder:'Display name'}).id('settings-display-input').onChange((value:string)=>this.displayNameInput=value)
        Button('Save display name').id('settings-display-save').enabled(!this.busy&&!!this.displayNameInput.trim()).onClick(()=>this.action(()=>this.saveDisplayName()))
        Text('Notification rules').fontSize(16)
        Text('Encrypted default: '+(this.defaultEncryptedMode||'…')).id('settings-notif-default').fontSize(14)
        Text('Room mentions: '+(this.roomMentionEnabled?'on':'off')).id('settings-notif-room-mention').fontSize(14)
        Text('Invites for me: '+(this.inviteForMeEnabled?'on':'off')).id('settings-notif-invite').fontSize(14)
        Text('Calls: '+(this.callRuleEnabled?'on':'off')).id('settings-notif-call').fontSize(14)
        Button('Toggle room mentions').id('settings-notif-toggle-mention').enabled(!this.busy).onClick(()=>this.action(()=>this.toggleRoomMention()))
        Button('Toggle invites for me').id('settings-notif-toggle-invite').enabled(!this.busy).onClick(()=>this.action(()=>this.toggleInviteForMe()))
        Button('Encrypted mentions only').id('settings-notif-mentions-only').enabled(!this.busy).onClick(()=>this.action(()=>this.setEncryptedMentionsOnly()))
        Button('Encrypted all messages').id('settings-notif-all-messages').enabled(!this.busy).onClick(()=>this.action(()=>this.setEncryptedAllMessages()))
        Button('Refresh identity').id('settings-refresh').enabled(!this.busy).onClick(()=>this.action(async()=>{await this.refreshIdentity();await this.refreshNotificationRules();}))
        Row({ space: 10 }) {
          Column({space:4}){
            Text('Share presence')
            Text('If turned off, you won’t be able to send or receive read receipts or typing notifications.').fontSize(12)
          }.alignItems(HorizontalAlign.Start).layoutWeight(1)
          Toggle({ type: ToggleType.Switch, isOn: this.sharePresence }).id('settings-public-read-receipts')
            .enabled(!this.busy).onChange((enabled: boolean) => this.action(async () => {
              this.writeFeaturePreference(this.client.sharePresencePreferencePath(), enabled);
              this.sharePresence = enabled;
            }))
        }
        if(this.pinnedSupported){
          Row({space:10}){
            Text('Pinned Events')
            Toggle({type:ToggleType.Switch,isOn:this.pinnedEnabled}).id('settings-pinned-events').onChange((enabled:boolean)=>this.action(()=>this.setPinnedFeature(enabled)))
          }
          Row({space:10}){
            Text('View message source')
            Toggle({type:ToggleType.Switch,isOn:this.pinnedSourceEnabled}).id('settings-view-message-source').onChange((enabled:boolean)=>{
              this.action(async()=>{this.writeFeaturePreference(this.pinnedSourcePath(),enabled);this.pinnedSourceEnabled=enabled;});
            })
          }
        }
        if(this.accountDeactivationAvailable){
          Button('Deactivate account').id('settings-deactivate-account').enabled(!this.busy)
            .backgroundColor('#fce8e6').fontColor('#b3261e')
            .onClick(()=>{this.clearDeactivationForm();this.screen='Deactivate account';})
        }
        if (this.slidingSyncSettingAvailable) {
          Text('Rust SDK').fontSize(16)
          Row({ space: 10 }) {
            Text('Enable Simplified Sliding Sync')
            Toggle({ type: ToggleType.Switch, isOn: this.simplifiedSlidingSync }).id('settings-simplified-sliding-sync')
              .enabled(!this.busy).onChange((enabled: boolean) => this.action(() => this.changeSlidingSyncPreference(enabled)))
          }
          Text('Changing this setting signs you out.').fontSize(14)
        }
        Button('Back to chats').id('settings-back').enabled(!this.busy).onClick(()=>this.screen='Rooms')
        Divider().margin({ top: 6, bottom: 6 })
        Row({ space: 10 }) {
          Text('Rich text editor')
          Toggle({ type: ToggleType.Switch, isOn: this.elementPrefs.richTextEditorEnabled }).id('settings-rich-text')
            .onChange((enabled: boolean) => {
              this.elementPrefs = {
                richTextEditorEnabled: enabled,
                sendReadReceipts: this.elementPrefs.sendReadReceipts,
                showDeveloperMode: this.elementPrefs.showDeveloperMode,
                shareAnalytics: this.elementPrefs.shareAnalytics,
                pushNotificationsEnabled: this.elementPrefs.pushNotificationsEnabled,
              };
            })
        }
        Button('Notification troubleshooter').id('settings-troubleshoot-push').enabled(!this.busy).onClick(() => {
          const res = runNotificationTroubleshooter(this.elementConfig.pushDistributorKind !== 'none', true, this.elementPrefs.pushNotificationsEnabled);
          this.elementDiagStatus = res.passed ? 'Push diagnostics OK (' + formatRelativeTimestamp(Date.now()) + ')' : 'Push diagnostics incomplete';
        })
        Button('Clear media cache').id('settings-clear-cache').enabled(!this.busy).onClick(() => {
          const est = planCacheClean(1024 * 1024, 256 * 1024, true);
          this.elementDiagStatus = 'Cleared ' + String(Math.round(est.freedBytes / 1024)) + ' KB media cache';
        })
        if (this.elementDiagStatus) {
          Text(this.elementDiagStatus).id('settings-diag-status').fontSize(12)
        }
        Text(this.elementConfig.versionName + ' · polls=' + String(this.elementFlags.isEnabled('feature_polls')) + ' · ' + String(validateCreateRoomInput({ name: 'Test', topic: '', isEncrypted: true, isDirect: false, visibility: 'private', invitedUserIds: [] }) === null) + ' · ' + String(validatePollDraft({ question: 'Q?', kind: 'disclosed', options: [{ id: '1', text: 'A', votes: 0 }, { id: '2', text: 'B', votes: 0 }], maxSelections: 1 }) === null)).id('settings-app-version').fontSize(11).fontColor('#666666')
      } else if(this.screen==='Room details') {
        Text(this.room.name || this.room.id).id('room-details-title').fontSize(26)
        Text(this.room.id).id('room-details-id')
        Text(this.room.encrypted?'End-to-end encrypted':'Not encrypted').id('room-encryption')
        if(this.room.membership===1){Button('Accept invitation').id('room-accept').enabled(!this.busy).onClick(()=>this.action(async()=>{await this.client.joinRoom(this.room.id);this.screen='Rooms';await this.readRooms();}))}
        else {
          Button('Open conversation').id('room-conversation').enabled(!this.busy).onClick(()=>this.action(()=>this.openConversation()))
          if (this.room.membership === 2 && this.roomReadState) {
            Text(this.roomReadState.hasUnread ? 'Unread' : 'Read').id('room-read-state')
            Button(this.roomReadState.hasUnread ? 'Mark as read' : 'Mark as unread').id('room-toggle-read')
              .enabled(!this.busy).onClick(() => this.action(() => this.changeRoomReadState(this.room.id, !this.roomReadState?.hasUnread)))
          }
          if(this.pinnedEnabled){
            Button('Pinned messages').id('room-pinned').enabled(!this.busy).onClick(()=>this.action(async()=>{await this.openConversation();await this.openPinnedMessages('Room details');}))
          }
          Button('People').id('room-members').enabled(!this.busy).onClick(()=>{this.memberQuery='';this.action(()=>this.loadMembers());})
          Text('Matrix call notify (no VoIP media / RingRTC)').fontSize(13)
          Text(this.callActive?'MatrixRTC call active':'No active MatrixRTC call').id('call-status').fontSize(15)
          if(this.callParticipants){Text('Participants: '+this.callParticipants).id('call-participants').fontSize(12)}
          Text(this.callNotifySent?'Call notify sent':'Call notify not sent').id('call-notify-status').fontSize(14)
          Button('Refresh call status').id('call-refresh').enabled(!this.busy).onClick(()=>this.action(()=>this.refreshCallStatus()))
          Button('Send call notify').id('call-notify-send').enabled(!this.busy).onClick(()=>this.action(()=>this.sendCallNotify()))
          TextInput({text:this.roomName,placeholder:'Room name'}).id('room-name').onChange((value:string)=>this.roomName=value)
          Button('Save name').id('room-name-save').enabled(!this.busy&&!!this.roomName.trim()).onClick(()=>this.action(async()=>{await this.client.roomName(this.room.id,this.roomName);this.notice='Room name updated';await this.readRooms();}))
          TextArea({text:this.roomTopic,placeholder:'Topic'}).id('room-topic').onChange((value:string)=>this.roomTopic=value)
          Button('Save topic').id('room-topic-save').enabled(!this.busy).onClick(()=>this.action(async()=>{await this.client.roomTopic(this.room.id,this.roomTopic);this.notice='Topic updated';await this.readRooms();}))
          TextInput({text:this.inviteUser,placeholder:'@user:server'}).id('room-invite-user').onChange((value:string)=>this.inviteUser=value)
          Button('Invite').id('room-invite-submit').enabled(!this.busy&&!!this.inviteUser.trim()).onClick(()=>this.action(async()=>{await this.client.inviteRoom(this.room.id,this.inviteUser);this.inviteUser='';this.notice='Invitation sent';}))
        }
        Button(this.room.membership===1?'Decline invitation':'Leave room').id('room-leave').enabled(!this.busy).onClick(()=>AlertDialog.show({title:this.room.membership===1?'Decline this invitation?':'Leave this room?',message:this.room.name || this.room.id,primaryButton:{value:'Cancel',action:()=>{}},secondaryButton:{value:'Leave',action:()=>{this.action(()=>this.leaveRoom());}}}))
        Button('Back to chats').id('room-details-back').enabled(!this.busy).onClick(()=>this.screen='Rooms')
      } else {
        Text(this.account).id('signed-in-account')
        Text('Chats').id('rooms-title').fontSize(28)
        Row({space:10}){Button('New room').id('new-room').enabled(!this.busy).onClick(()=>{this.roomName='';this.roomTopic='';this.screen='New room';});Button('Join room').id('join-room').enabled(!this.busy).onClick(()=>{this.roomTarget='';this.screen='Join room';})}
        Row({space:10}){Button('Security').id('security-open').enabled(!this.busy).onClick(()=>this.action(()=>this.openSecurity()));Button('Notifications').id('notifications-open').enabled(!this.busy).onClick(()=>this.openNotifications());Button('Settings').id('settings-open').enabled(!this.busy).onClick(()=>this.action(()=>this.openSettings()))}
        TextInput({ text:this.roomQuery, placeholder:'Search chats' }).id('rooms-search').onChange((value:string) => this.roomQuery = value)
        Row({ space: 8 }) {
          Button('All chats').id('rooms-filter-all').fontColor(this.unreadRoomsOnly ? '#06444d' : '#ffffff')
            .backgroundColor(this.unreadRoomsOnly ? '#e5f0f1' : '#06444d').onClick(() => this.unreadRoomsOnly = false)
          Button('Unreads').id('rooms-filter-unreads').fontColor(this.unreadRoomsOnly ? '#ffffff' : '#06444d')
            .backgroundColor(this.unreadRoomsOnly ? '#06444d' : '#e5f0f1').onClick(() => this.unreadRoomsOnly = true)
        }
        Button('Refresh chats').id('rooms-refresh').enabled(!this.busy).onClick(() => this.action(async () => { if (!this.syncRequested) { await this.client.startSync(); this.syncRequested = true; } await this.readRooms(); }))
        if (this.unreadRoomsOnly && this.rooms.some((room: MatrixRoom) => room.membership === 2 && !room.readState)) {
          Text('Some unread statuses are unavailable.').id('rooms-unread-unavailable')
        }
        if (!this.displayedRooms().length) {
          Text(this.unreadRoomsOnly ? 'No matching unread chats.' : 'No matching chats.').id('rooms-empty')
        }
        ForEach(this.displayedRooms(), (room:MatrixRoom) => {
          Column({ space:6 }) {
            Text(room.name || room.id).fontSize(20)
            Text(room.id).fontSize(12)
            if (room.topic) { Text(room.topic).fontSize(14) }
            Text(room.encrypted ? 'End-to-end encrypted' : 'Not encrypted').fontSize(12)
            if(room.membership===1){Text('Invitation')}
            else if (room.readState?.hasUnread) {
              Text(room.readState?.hasMentions ? 'Unread mention' : 'Unread').id('room-unread-' + room.id).fontSize(12)
            }
          }.id('room-' + room.id).alignItems(HorizontalAlign.Start).padding(12).width('100%').onClick(()=>this.action(()=>this.openRoom(room)))
            .gesture(LongPressGesture().onAction(() => this.action(() => this.roomReadActions(room))))
        }, (room:MatrixRoom) => JSON.stringify(room))
        if (this.syncError) { Text(this.syncError).id('rooms-error').fontColor('#b3261e') }
        Button('Sign out').id('logout').enabled(!this.busy).onClick(() => this.action(async () => this.signOut()))
      }
      if (this.busy) { LoadingProgress().width(44).height(44) }
      if (this.error) { Text(this.error).id('client-error').fontColor('#b3261e') }
    }.padding(24).width('100%')
    }.width('100%').height('100%')
    }
    }.width('100%').height('100%')
  }
}
