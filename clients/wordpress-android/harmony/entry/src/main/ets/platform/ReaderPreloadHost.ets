import common from '@ohos.app.ability.common';
import webview from '@ohos.web.webview';
import { Runtime } from '../app/Runtime';
import { ReaderPreloadQueue, ReaderPreloadTask } from '../core/ReaderPreload';
import { ReaderWebLoad } from '../core/ReaderWebLoad';
import { TEST_READER_DOM_TRACE } from '../core/ProductProfile';
import { NativeReaderRenderer } from './ReaderRenderer';
import { NativeReaderImages } from './ReaderImages';
import { NativeReaderCookieLease } from './ReaderCookiePolicy';
import { nativeReaderResources, readerNetworkAvailable } from './ReaderResources';
import { readerImageResponse } from './ReaderImageResponse';
import { readerMediaNetwork } from './ReaderMediaNetwork';
import { readerWebDocument } from './ReaderWebDocument';
import { NativeDrafts } from './NativeDrafts';

@Component
struct ReaderPreloadView {
  @Prop task:ReaderPreloadTask;
  queue:ReaderPreloadQueue=new ReaderPreloadQueue();
  private active:boolean=false;
  private closed:boolean=false;
  private disposed:boolean=false;
  private controller:webview.WebviewController=new webview.WebviewController();
  private renderer:NativeReaderRenderer=new NativeReaderRenderer();
  private lifecycle:ReaderWebLoad=new ReaderWebLoad();
  private images:NativeReaderImages|null=null;
  private cookies:NativeReaderCookieLease|null=null;
  private cancelView:()=>void=()=>{this.closed=true;this.stop();};
  aboutToAppear():void {
    this.active=true;this.closed=false;this.disposed=false;webview.WebviewController.initializeWebEngine();
    if(this.queue.bind(this.task.id,this.cancelView))this.prepare();
  }
  aboutToDisappear():void {this.disposed=true;this.stop();this.queue.unbind(this.task.id,this.cancelView);}
  private stop():void {this.active=false;this.renderer.cancel();this.images?.cancel();this.cookies?.close();this.cookies=null;}
  private finish():void {
    if(this.closed||this.disposed)return;this.closed=true;this.stop();this.queue.complete(this.task.id);
  }
  private current():boolean {
    if(!this.active||!Runtime.cloud)return false;
    try{Runtime.cloud.readerFeedHttp.checkContext(this.task.account);return true;}catch(error){return false;}
  }
  private async prepare():Promise<void>{
    try{
      await Runtime.cloudReady;
      if(!this.current()||!readerNetworkAvailable()){this.finish();return;}
      const context=getContext(this) as common.UIAbilityContext;
      this.cookies=new NativeReaderCookieLease();
      this.images=new NativeReaderImages(Runtime.cloud!.authentication,(url:string)=>webview.WebCookieManager.fetchCookieSync(url),readerMediaNetwork);
      const resources=await nativeReaderResources(context);if(!this.current()){this.finish();return;}
      const rendered=await this.renderer.render(this.task.document,resources.shell);if(!this.current()){this.finish();return;}
      const html=this.lifecycle.update(rendered.html);if(html)this.load(html);
    }catch(error){this.finish();}
  }
  private load(html:string):void {this.controller.loadData(readerWebDocument(html),'text/html','base64');}
  private async pageFinished():Promise<void>{
    if(!this.current()){this.finish();return;}
    try{
      const title=await this.controller.runJavaScript('document.title');
      if(!this.current()||(title!=='"Reader Post"'&&title!=='Reader Post'))return;
      if(TEST_READER_DOM_TRACE){
        const dom=await this.controller.runJavaScript('JSON.stringify({title:document.title,text:document.body.textContent,firstParagraphColor:document.querySelector("p")?getComputedStyle(document.querySelector("p")).color:"",images:Array.from(document.images).map(image=>({src:image.src,complete:image.complete,width:image.naturalWidth,height:image.naturalHeight})),iframes:document.querySelectorAll("iframe").length})');
        const context=getContext(this) as common.UIAbilityContext;
        if(this.current())await new NativeDrafts(context.filesDir+'/reader-preload-'+this.task.id+'.json').write(JSON.stringify({post:this.task.document.address,dom}));
      }
    }catch(error){}
    this.finish();
  }
  build(){
    Web({src:'about:blank',controller:this.controller}).width(1).height(1)
      .focusable(false)
      .javaScriptAccess(true).domStorageAccess(false).fileAccess(false)
      .onControllerAttached(()=>this.lifecycle.attach())
      .onPageEnd(()=>{const html=this.lifecycle.pageEnd();if(html)this.load(html);else if(this.lifecycle.documentDispatched())this.pageFinished();})
      .onInterceptRequest((event)=>(event?readerImageResponse(this.images,this.task.document,event.request.getRequestUrl(),()=>this.current()):null)!)
  }
}

// Always hosted by the activity root. Opening an article or switching a tab
// does not discard the source's in-progress Web caching fragment.
@Component
export struct ReaderPreloadHost {
  @State private tasks:ReaderPreloadTask[]=[];
  private queue:ReaderPreloadQueue|null=null;
  private unsubscribe:(()=>void)|null=null;
  private active:boolean=false;
  aboutToAppear():void {
    this.active=true;
    Runtime.cloudReady.then(()=>{if(!this.active||!Runtime.cloud)return;
      this.queue=Runtime.cloud.readerPreloads;
      this.unsubscribe=this.queue.subscribe((tasks:ReaderPreloadTask[])=>{if(this.active)this.tasks=tasks;});
    }).catch(()=>{});
  }
  aboutToDisappear():void {this.active=false;this.unsubscribe?.();this.unsubscribe=null;}
  build(){
    Stack(){ForEach(this.tasks,(task:ReaderPreloadTask)=>{
      if(this.queue){ReaderPreloadView({task,queue:this.queue})}
    },(task:ReaderPreloadTask)=>String(task.id))}.width(1).height(1).opacity(0).hitTestBehavior(HitTestMode.None).accessibilityLevel('no-hide-descendants')
  }
}
