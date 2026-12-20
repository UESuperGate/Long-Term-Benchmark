import webview from '@ohos.web.webview';
import { HttpReply } from '../core/WordPress';
import { domainNavigation } from '../core/DomainNavigation';

interface DomainDocument {html:string;}

@Component
export struct DomainDetails {
  @Prop address:string='';
  @Prop domain:string='';
  @Prop checkout:boolean=false;
  @Prop legacySameHost:boolean=false;
  onCheckoutReturn:(address:string)=>void=(_address:string):void=>{};
  requestDocument:(address:string)=>Promise<HttpReply>=(_address:string)=>Promise.reject(new Error('Domain details unavailable'));
  onExternal:(address:string)=>void=(_address:string):void=>{};
  private controller:webview.WebviewController=new webview.WebviewController();
  @State private error:string='';

  private resource(address:string, mainFrame:boolean):WebResourceResponse {
    const response=new WebResourceResponse();
    if(!mainFrame || (this.checkout ? address!==this.address : domainNavigation(address,this.domain,this.legacySameHost)!=='contained')){
      response.setResponseCode(403);
      response.setReasonMessage('Blocked');
      response.setResponseData('');
      response.setResponseIsReady(true);
      return response;
    }
    response.setResponseIsReady(false);
    this.requestDocument(address).then((reply:HttpReply):void=>{
      const page=reply.status===200 ? JSON.parse(reply.body) as DomainDocument : null;
      const valid=page!==null && typeof page.html==='string';
      response.setResponseData(valid ? page.html : 'The domain service is unavailable.');
      response.setResponseMimeType('text/html');
      response.setResponseEncoding('UTF-8');
      response.setResponseCode(valid ? 200 : 503);
      response.setReasonMessage(valid ? 'OK' : 'Unavailable');
      response.setResponseIsReady(true);
    }).catch(():void=>{
      response.setResponseData('');
      response.setResponseCode(503);
      response.setReasonMessage('Unavailable');
      response.setResponseIsReady(true);
      this.error='Could not load domain details.';
    });
    return response;
  }

  build(){
    Column(){
      if(this.error){Text(this.error).id('domain-details-error')}
      Web({src:this.address,controller:this.controller}).id(this.checkout?'domain-checkout-web':'domain-details-web')
        .javaScriptAccess(false).domStorageAccess(false).fileAccess(false).mixedMode(MixedMode.None)
        .onLoadIntercept((event)=>{
          if(!event || !event.data.isMainFrame())return true;
          const url=event.data.getRequestUrl();
          if(this.checkout){
            if(url===this.address)return false;
            this.onCheckoutReturn(url);
            return true;
          }
          const destination=domainNavigation(url,this.domain,this.legacySameHost);
          if(destination==='contained')return false;
          if(destination==='external')this.onExternal(url);
          return true;
        })
        .onInterceptRequest((event)=>event ? this.resource(event.request.getRequestUrl(),event.request.isMainFrame()) : this.resource('',false))
        .layoutWeight(1).width('100%')
    }.width('100%').height('100%')
  }
}
