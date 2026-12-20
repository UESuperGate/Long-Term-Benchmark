import common from '@ohos.app.ability.common';
import window from '@ohos.window';
import resourceManager from '@ohos.resourceManager';
import connection from '@ohos.net.connection';
import { ReaderShellResources } from '../core/ReaderPresentation';
import { NativeReaderCss } from './ReaderCss';

export interface NativeReaderResources {dark:boolean;shell:ReaderShellResources;}
export function readerNetworkAvailable():boolean {
  try{return connection.getDefaultNetSync().netId>0;}catch(error){return false;}
}
export async function nativeReaderResources(context:common.UIAbilityContext):Promise<NativeReaderResources>{
  const config=context.resourceManager.getConfigurationSync();
  const dark=config.colorMode===resourceManager.ColorMode.DARK,rgb=dark?'255, 255, 255':'0, 0, 0';
  const mainWindow=await window.getLastWindow(context);
  const widthVp=px2vp(mainWindow.getWindowProperties().windowRect.width);
  return {dark,shell:{cssUrl:await new NativeReaderCss(context.filesDir).url(),rtlOrMixed:false,tiledGallery:false,
    wideDisplay:widthVp>640,sansSerif:false,marginPx:Math.round(vp2px(8)),
    textColor:'rgba('+rgb+', 0.87)',greyMediumDark:'rgba('+rgb+', 0.6)',
    greyExtraLight:'rgba('+rgb+', 0.2)',greyDisabled:'rgba('+rgb+', 0.38)',
    greyLight:'rgba('+rgb+', 0.38)',linkColor:dark?'#399ce3':'#0675c4',scriptUrls:[]}};
}
