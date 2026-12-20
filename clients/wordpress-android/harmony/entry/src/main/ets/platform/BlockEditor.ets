import common from '@ohos.app.ability.common';
import webview from '@ohos.web.webview';
import util from '@ohos.util';
import { Runtime } from '../app/Runtime';
import { siteRestUrl } from '../core/SiteRest';
import { Media } from '../core/Content';

interface SiteRequestOptions {path?:string;url?:string;method?:string;data?:Object|string;body?:string;headers?:Record<string,string>;}
interface SiteRequest {id:number;options:SiteRequestOptions;}
interface AuthRestResult {slug:string;postId:string;title:string;}
interface RestUserPayload {slug?:string;}
interface RestPostPayload {id?:number|string;}
interface EditorMessage {type:string;value:string|SiteRequest|AuthRestResult;}
class EditorBridge {
  receive:(value:string)=>void=(_value:string):void=>{};
  postMessage(value:string):void {if(value.length>16*1024*1024)throw new Error('Editor message is too large');this.receive(value);}
}

@Component
export struct BlockEditor {
  @Prop content:string='';
  @Prop mediaToInsert:Media|null=null;
  onMediaInserted:()=>void=():void=>{};
  onContent:(value:string)=>void=(_value:string):void=>{};
  onFlushReady:(flush:()=>Promise<void>)=>void=(_flush:()=>Promise<void>):void=>{};
  private flushResolve:(()=>void)|null=null;
  private flushReject:((reason:Error)=>void)|null=null;
  private flushTimer:number=-1;
  private pendingFlush:Promise<void>|null=null;
  private flushCallback:()=>Promise<void>=()=>this.flush();
  onFailure:(message:string)=>void=(_message:string):void=>{};
  @State private error:string='';
  @State private restUser:string='';
  @State private restDraft:string='';
  @State private restStatus:string='';
  @State private restBusy:boolean=false;
  private controller:webview.WebviewController=new webview.WebviewController();
  private bridge:EditorBridge=new EditorBridge();
  private html:string='';
  private assets:Record<string,string>={};
  private allowDocumentLoad:boolean=true;
  private active:boolean=true;
  aboutToAppear():void {
    this.active=true;this.bridge.receive=(value:string)=>this.message(value);
    try{
      const resources=(getContext(this) as common.UIAbilityContext).resourceManager;
      this.html=new util.TextDecoder().decodeWithStream(resources.getRawFileContentSync('block-editor/index.html'));
      // HTTP self-hosted sites are supported by the app. Permit their passive media
      // origin only; scripts, frames and direct API connections keep their CSP limits.
      const origin=Runtime.selected?Runtime.selected.url.match(/^http:\/\/[A-Za-z0-9.\-\[\]:]+(?=\/|$)/):null;
      if(origin)this.html=this.html.replace("img-src 'self' https: data: blob:","img-src 'self' https: data: blob: "+origin[0]).replace('media-src https: blob:','media-src https: blob: '+origin[0]);
      this.assets=JSON.parse(new util.TextDecoder().decodeWithStream(resources.getRawFileContentSync('block-editor/asset-manifest.json'))) as Record<string,string>;
    }catch(error){this.fail((error as Error).message);}
  }
  aboutToDisappear():void {
    this.active=false;this.bridge.receive=(_value:string):void=>{};
    if(Runtime.flushEditor===this.flushCallback)Runtime.flushEditor=null;
    if(this.flushReject)this.flushReject(new Error('The editor closed before its changes were saved'));
    this.clearFlush();
  }
  private fail(message:string):void {this.error=message;this.onFailure(message);if(this.flushReject){this.flushReject(new Error(message));this.clearFlush();}}
  private clearFlush():void{if(this.flushTimer>=0)clearTimeout(this.flushTimer);this.flushTimer=-1;this.flushResolve=null;this.flushReject=null;this.pendingFlush=null;}
  private flush():Promise<void>{
    if(this.pendingFlush)return this.pendingFlush;
    if(!this.active)return Promise.reject(new Error('The editor is closed'));
    this.pendingFlush=new Promise<void>((resolve,reject)=>{this.flushResolve=resolve;this.flushReject=reject;this.flushTimer=setTimeout(()=>this.fail('Editor could not save its latest changes. Try again.'),10000);this.controller.runJavaScript('window.WordPressBlockEditor.flush().then(value=>window.WordPressEditorBridge.postMessage(JSON.stringify({type:"flushed",value}))).catch(error=>window.WordPressEditorBridge.postMessage(JSON.stringify({type:"error",value:String(error)})))').catch((error:Error)=>this.fail(error.message));});
    return this.pendingFlush;
  }
  private message(value:string):void {
    if(!this.active)return;
    try{
      const message=JSON.parse(value) as EditorMessage;
      if(message.type==='ready')this.loadContent();
      else if(message.type==='change'&&typeof message.value==='string')this.onContent(message.value);
      else if(message.type==='flushed'&&typeof message.value==='string'){this.onContent(message.value);const done=this.flushResolve;this.clearFlush();if(done)done();}
      else if(message.type==='error'&&typeof message.value==='string'){this.restBusy=false;this.fail(message.value);}
      else if(message.type==='auth-rest'){
        const result=message.value as AuthRestResult;
        this.restUser=result.slug;this.restDraft=result.postId;this.restStatus='REST authenticated';this.restBusy=false;
      }
      else if(message.type==='request')this.siteRequest(message.value as SiteRequest);
    }catch(error){this.fail((error as Error).message);}
  }
  private async loadContent():Promise<void>{
    try{await this.controller.runJavaScript('window.WordPressBlockEditor.load('+JSON.stringify(this.content)+')');if(this.mediaToInsert){await this.controller.runJavaScript('window.WordPressBlockEditor.insertMedia('+JSON.stringify(this.mediaToInsert)+')');this.onMediaInserted();}Runtime.flushEditor=this.flushCallback;this.onFlushReady(this.flushCallback);}
    catch(error){this.fail((error as Error).message);}
  }
  private async verifyAuthRest():Promise<void> {
    if(this.restBusy)return;
    this.restBusy=true;this.restStatus='Checking authenticated REST…';this.restUser='';this.restDraft='';this.error='';
    try{
      if(!Runtime.selected)throw new Error('Select your site first');
      // Native cookie+nonce (or Application Password fallback) via Runtime.siteRest — not the WebView bridge.
      const meReply=await Runtime.siteRest('/wp/v2/users/me');
      if(meReply.status<200||meReply.status>=300)throw new Error('Authenticated REST did not return the current user: HTTP '+meReply.status);
      const me=JSON.parse(meReply.body) as RestUserPayload;
      const slug=me.slug?String(me.slug):'';
      if(!slug)throw new Error('Authenticated REST did not return the current user');
      const title='Native auth REST '+Date.now();
      const createReply=await Runtime.siteRest('/wp/v2/posts',{method:'POST',body:JSON.stringify({title:title,status:'draft',content:'<!-- wp:paragraph --><p>Auth REST native.</p><!-- /wp:paragraph -->'})});
      if(createReply.status<200||createReply.status>=300)throw new Error('Authenticated REST could not create a draft: HTTP '+createReply.status);
      const post=JSON.parse(createReply.body) as RestPostPayload;
      const postId=post.id!==undefined&&post.id!==null?String(post.id):'';
      if(!postId||!/^\d+$/.test(postId))throw new Error('Authenticated REST could not create a draft');
      try{await Runtime.siteRest('/wp/v2/posts/'+postId+'?force=true',{method:'DELETE'});}catch(_cleanup){}
      if(!this.active)return;
      this.restUser=slug;this.restDraft=postId;this.restStatus='REST authenticated';this.restBusy=false;
    }catch(error){this.restBusy=false;this.restStatus='';this.fail((error as Error).message);}
  }
  private async siteRequest(request:SiteRequest):Promise<void> {
    if(!Number.isSafeInteger(request.id)||request.id<1)return;
    let body='null',error='';
    try{
      if(!Runtime.selected)throw new Error('Select your site first');
      const method=(request.options.method||'GET').toUpperCase();
      if(!['GET','POST','PUT','PATCH','DELETE'].includes(method))throw new Error('Unsupported editor site method');
      // Keep the bridge on the selected installation; FluxC cookie+nonce authenticates mutations.
      let path=request.options.path||'';
      if(!path){
        const resolved=siteRestUrl(Runtime.selected.url,'',request.options.url||'');
        const marker='rest_route=',at=resolved.indexOf(marker);if(at<0)throw new Error('The editor requested an invalid site address');
        const encoded=resolved.substring(at+marker.length),amp=encoded.indexOf('&');
        path=decodeURIComponent(amp<0?encoded:encoded.substring(0,amp))+(amp<0?'':'?'+encoded.substring(amp+1));
      }else siteRestUrl(Runtime.selected.url,path);
      if(!path.startsWith('/wp/v2'))throw new Error('The editor requested an unsupported REST route');
      let payload:string|undefined=undefined;
      if(request.options.body!==undefined)payload=request.options.body;
      else if(request.options.data!==undefined)payload=typeof request.options.data==='string'?request.options.data:JSON.stringify(request.options.data);
      const reply=await Runtime.siteRest(path,{method,body:payload,headers:request.options.headers});
      if(reply.status<200||reply.status>=300)throw new Error('The site request failed: HTTP '+reply.status);
      JSON.parse(reply.body);body=reply.body;
    }catch(caught){error=(caught as Error).message;}
    if(this.active)await this.controller.runJavaScript('window.WordPressBlockEditor.respond('+request.id+',JSON.parse('+JSON.stringify(body)+'),'+JSON.stringify(error)+')').catch(()=>{});
  }
  private resource(url:string):WebResourceResponse {
    const response=new WebResourceResponse();response.setResponseIsReady(true);
    if(url==='https://wordpress-editor.local/index.html'){response.setResponseData(this.html);response.setResponseMimeType('text/html');response.setResponseEncoding('UTF-8');response.setResponseCode(200);response.setReasonMessage('OK');return response;}
    const prefix='https://wordpress-editor.local/',path=url.startsWith(prefix)?url.substring(prefix.length).split('?')[0]:'';
    if(!path||path.includes('..')||path.includes('%')||!Object.keys(this.assets).includes(path)){response.setResponseData('');response.setResponseCode(403);response.setReasonMessage('Blocked');return response;}
    try {const data=(getContext(this) as common.UIAbilityContext).resourceManager.getRawFileContentSync('block-editor/'+path);response.setResponseData(data.buffer as ArrayBuffer);response.setResponseMimeType(this.assets[path]);response.setResponseEncoding('UTF-8');response.setResponseCode(200);response.setReasonMessage('OK');}
    catch(error){response.setResponseData('');response.setResponseCode(404);response.setReasonMessage('Missing editor resource');}
    return response;
  }
  build(){
    Column(){
      if(this.error){Text(this.error).id('block-editor-error').fontColor('#b32d2e')}
      Row({space:8}){
        Button('Verify REST').id('block-editor-auth-rest').enabled(!this.restBusy).onClick(()=>this.verifyAuthRest())
        if(this.restStatus){Text(this.restStatus).id('block-editor-rest-status')}
      }.width('100%')
      if(this.restUser){Text(this.restUser).id('block-editor-rest-user')}
      if(this.restDraft){Text(this.restDraft).id('block-editor-rest-draft')}
      Web({src:'https://wordpress-editor.local/index.html',controller:this.controller}).id('block-editor-web').javaScriptAccess(true).domStorageAccess(true).fileAccess(false).onlineImageAccess(true).mixedMode(MixedMode.All)
        .javaScriptProxy({object:this.bridge,name:'WordPressEditorBridge',methodList:['postMessage'],controller:this.controller})
        .onConsole((event)=>{if(event&&event.message.getMessageLevel()===MessageLevel.Error)this.fail(event.message.getMessage().substring(0,500));return false;})
        .onErrorReceive((event)=>{if(event&&event.request.isMainFrame())this.fail('Editor could not load: '+event.error.getErrorInfo());})
        .onInterceptRequest((event)=>{if(event&&event.request.getRequestUrl().startsWith('https://wordpress-editor.local/'))return this.resource(event.request.getRequestUrl());return null;})
        .onLoadIntercept((event)=>{if(!event)return true;const url=event.data.getRequestUrl();if(this.allowDocumentLoad&&(url.startsWith('data:text/html;')||url==='https://wordpress-editor.local/index.html')){this.allowDocumentLoad=false;return false;}return url!=='about:blank';})
        .layoutWeight(1).width('100%')
    }.width('100%').height('100%')
  }
}
