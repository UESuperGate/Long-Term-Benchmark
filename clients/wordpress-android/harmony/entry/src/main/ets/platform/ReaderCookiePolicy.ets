import webview from '@ohos.web.webview';

// Android applies this setting to each Reader WebView. ArkWeb exposes an
// application-wide setting: overlapping article/preload views must share one
// lease and restore the real previous value only after the last view closes.
export class NativeReaderCookieLease {
  private static users:number=0;
  private static previous:boolean=false;
  private active:boolean=false;
  constructor(){
    if(NativeReaderCookieLease.users===0){
      NativeReaderCookieLease.previous=webview.WebCookieManager.isThirdPartyCookieAllowed();
      webview.WebCookieManager.putAcceptThirdPartyCookieEnabled(true);
    }
    NativeReaderCookieLease.users++;this.active=true;
  }
  close():void {
    if(!this.active)return;
    if(NativeReaderCookieLease.users===1)webview.WebCookieManager.putAcceptThirdPartyCookieEnabled(NativeReaderCookieLease.previous);
    NativeReaderCookieLease.users--;this.active=false;
  }
}
