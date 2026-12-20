import webview from '@ohos.web.webview';
import common from '@ohos.app.ability.common';
import { ReaderWebLoad } from '../core/ReaderWebLoad';

// ReaderActivityLauncher.openUrlInternal keeps non-native Discover permalinks
// inside a real Web view, with the original Reader Referer. Browser cookies
// remain the OS store; no API bearer is forwarded to a publisher/CDN.
// Global WP.com login-cookie bootstrapping remains a separate CookieJar task.
@Component
export struct ReaderUrlPanel {
  @Prop address:string='';
  onClose:()=>void=()=>{};
  onBackReady:(handler:()=>boolean)=>void=()=>{};
  private controller:webview.WebviewController=new webview.WebviewController();
  private load:ReaderWebLoad=new ReaderWebLoad();
  private active:boolean=false;
  @State private error:string='';
  aboutToAppear():void {
    this.active=true;this.load.update(this.address);this.onBackReady(()=>this.back());
    webview.WebviewController.initializeWebEngine();
  }
  aboutToDisappear():void {this.active=false;this.onBackReady(()=>false);}
  private back():boolean {try{if(this.controller.accessBackward()){this.controller.backward();return true;}}catch(error){}return false;}
  private pageEnd():void {
    if(!this.active)return;const url=this.load.pageEnd();if(!url)return;
    if(!/^https?:\/\//i.test(url)){this.error='Could not open this Reader link.';return;}
    this.controller.loadUrl(url,[{headerKey:'Referer',headerValue:'https://wordpress.com'}]);
  }
  build(){Column({space:8}){
    Button('Back to Reader').id('reader-url-close').onClick(()=>this.onClose())
    if(this.error){Text(this.error).id('reader-url-error')}
    Web({src:'about:blank',controller:this.controller}).id('reader-url-web').width('100%').layoutWeight(1)
      .javaScriptAccess(true).domStorageAccess(true).fileAccess(false)
      .onControllerAttached(()=>this.load.attach())
      .onPageEnd(()=>this.pageEnd())
      .onLoadIntercept((event)=>{
        if(!event||!event.data.isMainFrame())return false;const url=event.data.getRequestUrl();
        if(/^https?:\/\//i.test(url)||url.startsWith('about:'))return false;
        if(!url.startsWith('javascript:')&&!url.startsWith('file:')){
          const context=getContext(this) as common.UIAbilityContext;context.startAbility({action:'ohos.want.action.viewData',uri:url}).catch(()=>{if(this.active)this.error='Could not open this Reader link.';});
        }return true;
      })
  }.width('100%').height('100%')}
}
