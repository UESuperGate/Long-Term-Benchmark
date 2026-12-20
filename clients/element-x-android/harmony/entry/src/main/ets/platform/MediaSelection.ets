import common from '@ohos.app.ability.common';
import fs from '@ohos.file.fs';
import picker from '@ohos.file.picker';
import photoAccessHelper from '@ohos.file.photoAccessHelper';
import image from '@ohos.multimedia.image';

export interface SelectedMatrixMedia {
  path:string;
  directory:string;
  name:string;
  size:number;
  mime:string;
  width:number;
  height:number;
}

// System pickers grant access to the selected URI. Only the app's temporary
// copy is removed; the user's original document/photo is never changed.
export class MediaSelection {
  private static serial:number=0;
  private static filename(uri:string):string {
    const path=uri.split('?')[0];
    let name=decodeURIComponent(path.slice(path.lastIndexOf('/')+1));
    name=name.replace(/[\\/:\x00-\x1f\x7f]/g,'_');
    return !name||name.startsWith('.')?'attachment.bin':name;
  }
  static discard(context:common.UIAbilityContext,item:SelectedMatrixMedia):void {
    const prefix=context.filesDir+'/matrix-outgoing/';
    if(!item.directory.startsWith(prefix)||item.directory.slice(prefix.length).includes('/')||
      item.path!==item.directory+'/'+item.name||item.name.includes('/')||item.name.includes('\\')) {
      throw new Error('Invalid owned attachment copy');
    }
    if(fs.accessSync(item.path))fs.unlinkSync(item.path);
    if(fs.accessSync(item.directory))fs.rmdirSync(item.directory);
  }
  private static copy(context:common.UIAbilityContext,uri:string):SelectedMatrixMedia {
    const name=MediaSelection.filename(uri);
    const root=context.filesDir+'/matrix-outgoing';
    if(!fs.accessSync(root))fs.mkdirSync(root,true);
    let directory='';
    for(let attempt:number=0;attempt<20;attempt++){
      const candidate=root+'/'+Date.now().toString()+'-'+(++MediaSelection.serial).toString();
      if(!fs.accessSync(candidate)){fs.mkdirSync(candidate);directory=candidate;break;}
    }
    if(!directory)throw new Error('Unable to allocate an attachment copy');
    const item:SelectedMatrixMedia={path:'',directory:directory,name:name,size:0,mime:'application/octet-stream',width:0,height:0};
    item.path=directory+'/'+item.name;
    try {
      const source=fs.openSync(uri,fs.OpenMode.READ_ONLY);
      try {
        const info=fs.statSync(source.fd);
        if(!info.isFile()||info.size<1||info.size>16*1024*1024)throw new Error('Choose a file between 1 byte and 16 MiB');
        const target=fs.openSync(item.path,fs.OpenMode.CREATE|fs.OpenMode.READ_WRITE|fs.OpenMode.TRUNC);
        try {
          fs.copyFileSync(source.fd,target.fd);
          fs.fsyncSync(target.fd);
          item.size=fs.statSync(target.fd).size;
          if(item.size!==info.size)throw new Error('The selected file changed while it was copied');
        } finally { fs.closeSync(target); }
      } finally { fs.closeSync(source); }
      return item;
    } catch(error) {
      MediaSelection.discard(context,item);
      throw error as Error;
    }
  }
  static async document(context:common.UIAbilityContext):Promise<SelectedMatrixMedia|undefined> {
    const options=new picker.DocumentSelectOptions();options.maxSelectNumber=1;
    const selected=await new picker.DocumentViewPicker(context).select(options);
    if(selected.length===0)return undefined;
    if(selected.length!==1)throw new Error('Select one document');
    return MediaSelection.copy(context,selected[0]);
  }
  static async picture(context:common.UIAbilityContext):Promise<SelectedMatrixMedia|undefined> {
    const options=new photoAccessHelper.PhotoSelectOptions();
    options.MIMEType=photoAccessHelper.PhotoViewMIMETypes.IMAGE_TYPE;
    options.maxSelectNumber=1;options.isPhotoTakingSupported=false;
    const selected=await new photoAccessHelper.PhotoViewPicker().select(options);
    if(selected.photoUris.length===0)return undefined;
    if(selected.photoUris.length!==1)throw new Error('Select one image');
    const item=MediaSelection.copy(context,selected.photoUris[0]);
    try {
      const source=image.createImageSource(item.path);
      try {
        const encoded=await source.getImageInfo();
        const pixels=await source.createPixelMap();
        try {
          const decoded=await pixels.getImageInfo();
          if(decoded.size.width<1||decoded.size.height<1||decoded.size.width>65535||decoded.size.height>65535||
            decoded.size.width!==encoded.size.width||decoded.size.height!==encoded.size.height||!encoded.mimeType.startsWith('image/')) {
            throw new Error('The selected image could not be decoded');
          }
          item.width=decoded.size.width;item.height=decoded.size.height;item.mime=encoded.mimeType;
        } finally { await pixels.release(); }
      } finally { await source.release(); }
      return item;
    } catch(error) { MediaSelection.discard(context,item);throw error as Error; }
  }
}
