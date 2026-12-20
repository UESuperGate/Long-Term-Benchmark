import { OAUTH_CALLBACK_URI } from './OAuthCallback';
export class OidcRedirect {
  private static listener: ((uri:string)=>void)|undefined;

  static subscribe(listener:((uri:string)=>void)|undefined):void {
    OidcRedirect.listener=listener;
  }

  static receive(uri:string):void {
    if(uri.length<=8192&&uri.startsWith(OAUTH_CALLBACK_URI+'?')&&!/[#\s]/.test(uri)){
      OidcRedirect.listener?.(uri);
    }
  }
}
