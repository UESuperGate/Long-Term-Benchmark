import FormExtensionAbility from '@ohos.app.form.FormExtensionAbility';
import formBindingData from '@ohos.app.form.formBindingData';
import formProvider from '@ohos.app.form.formProvider';
import Want from '@ohos.app.ability.Want';
import fs from '@ohos.file.fs';
import { MediaWiki } from '../core/MediaWiki';
import { FeaturedWidgetCache } from '../core/FeaturedWidget';
import { Article, LibraryState, htmlText, validLanguage } from '../core/WikiModel';
import { articleUrl } from '../core/ReaderSelection';
import { NativeStateStorage } from '../platform/NativeStorage';
import { WikiHttp } from '../platform/WikiHttp';

interface FeaturedBinding {title:string;description:string;url:string;image:string;warning:string;formImages:Record<string,number>;}
export default class FeaturedWidget extends FormExtensionAbility {
  private pending:Promise<void>=Promise.resolve();
  onAddForm(want:Want):formBindingData.FormBindingData {
    const id=String(want.parameters?.['ohos.extra.param.key.form_identity'] || '');
    if(id)this.update(id);
    return formBindingData.createFormBindingData({title:'Featured article',description:'Loading today’s article…',url:'',image:'',warning:''});
  }
  onUpdateForm(id:string):void {this.update(id);}
  onFormEvent(id:string,_message:string):void {this.update(id,true);}
  private update(id:string,force:boolean=false):void {
    this.pending=this.pending.catch(()=>{}).then(()=>this.refresh(id,force)).catch((error:Error)=>console.warn('Featured widget refresh failed: '+error.message));
  }
  private language():string {
    const path=this.context.filesDir+'/library.json';
    if(!fs.accessSync(path))return 'en';
    const state=JSON.parse(fs.readTextSync(path)) as LibraryState;
    return validLanguage(state.settings.language);
  }
  private async refresh(id:string,force:boolean):Promise<void> {
    let file:fs.File|null=null;
    try{
      const language=this.language(),directory=this.context.filesDir+'/widgets';
      if(!fs.accessSync(directory))fs.mkdirSync(directory);
      // Public feed work never loads or writes the signed-in browser session.
      const http=new WikiHttp(true),api=new MediaWiki(http),cache=new FeaturedWidgetCache(new NativeStateStorage(directory,'featured-'+language+'.json'));
      const result=await cache.load(language,()=>api.featuredArticle(language,new Date().toISOString().substring(0,10)),force),page:Article=result.page;
      const data:FeaturedBinding={title:htmlText(page.title.replace(/_/g,' ')),description:htmlText(page.description),url:articleUrl(page),image:'',warning:result.stale?'Saved article':'',formImages:{}};
      if(page.thumbnail){
        const imagePath=directory+'/featured-'+language+'.image',urlPath=imagePath+'.url';
        try{
          if(!fs.accessSync(imagePath)||!fs.accessSync(urlPath)||fs.readTextSync(urlPath)!==page.thumbnail){
            const reply=await http.download(page.thumbnail);if(!reply.mime.startsWith('image/')||reply.bytes.byteLength>2*1024*1024)throw new Error('Widget thumbnail is unavailable');
            const target=fs.openSync(imagePath+'.tmp',fs.OpenMode.CREATE|fs.OpenMode.WRITE_ONLY|fs.OpenMode.TRUNC);
            try{let offset=0;while(offset<reply.bytes.byteLength){const count=fs.writeSync(target.fd,reply.bytes.slice(offset));if(count<=0)throw new Error('Widget image write failed');offset+=count;}fs.fsyncSync(target.fd);}finally{fs.closeSync(target);}
            fs.renameSync(imagePath+'.tmp',imagePath);await new NativeStateStorage(directory,'featured-'+language+'.image.url').write(page.thumbnail);
          }
          file=fs.openSync(imagePath,fs.OpenMode.READ_ONLY);data.formImages['featured']=file.fd;data.image='memory://featured';
        }catch(error){console.warn('Featured widget thumbnail: '+(error as Error).message);}
      }
      await formProvider.updateForm(id,formBindingData.createFormBindingData(data));
    }catch(error){
      await formProvider.updateForm(id,formBindingData.createFormBindingData({title:'Featured article',description:'Unable to load. Tap Refresh to try again.',url:'',image:'',warning:''}));
      throw error as Error;
    }finally{if(file)fs.closeSync(file);}
  }
}
