import { systemShare } from '@kit.ShareKit';
import { uniformTypeDescriptor } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import image from '@ohos.multimedia.image';
import fs from '@ohos.file.fs';
import fileUri from '@ohos.file.fileuri';

// The system share service grants the receiver access to this application URI.
export class ImageShare {
  static async show(context:common.UIAbilityContext,bytes:ArrayBuffer,title:string,url:string):Promise<void> {
    const source=image.createImageSource(bytes),packer=image.createImagePacker();
    let jpeg:ArrayBuffer;
    try{jpeg=await packer.packing(source,{format:'image/jpeg',quality:90});}
    finally{await packer.release();await source.release();}
    await ImageShare.showJpeg(context,jpeg,title,url);
  }

  static async showSnapshot(context:common.UIAbilityContext,bitmap:image.PixelMap,title:string,caption:string):Promise<void> {
    const packer=image.createImagePacker();
    let jpeg:ArrayBuffer;
    try{jpeg=await packer.packing(bitmap,{format:'image/jpeg',quality:90});}
    finally{await packer.release();}
    await ImageShare.showJpeg(context,jpeg,title,caption);
  }

  private static async showJpeg(context:common.UIAbilityContext,jpeg:ArrayBuffer,title:string,caption:string):Promise<void> {
    const directory=context.cacheDir+'/shared-images';
    if(!fs.accessSync(directory))fs.mkdirSync(directory);
    // Retain recent files while another application may still be consuming them.
    for(const name of fs.listFileSync(directory)){
      const timestamp=/^image-([0-9]+)-[0-9]+\.jpg$/.exec(name);
      if(timestamp && Date.now()-Number(timestamp[1])>24*60*60*1000)fs.unlinkSync(directory+'/'+name);
    }
    const path=directory+'/image-'+Date.now()+'-'+Math.floor(Math.random()*1000000000)+'.jpg';
    const file=fs.openSync(path,fs.OpenMode.CREATE|fs.OpenMode.WRITE_ONLY|fs.OpenMode.TRUNC);
    try{
      let offset=0;while(offset<jpeg.byteLength){const count=fs.writeSync(file.fd,jpeg.slice(offset));if(count<=0)throw new Error('Image could not be saved for sharing');offset+=count;}
      fs.fsyncSync(file.fd);
    }finally{fs.closeSync(file);}
    const data=new systemShare.SharedData({utd:uniformTypeDescriptor.UniformDataType.JPEG,uri:fileUri.getUriFromPath(path),title,description:caption,content:caption});
    await new systemShare.ShareController(data).show(context,{previewMode:systemShare.SharePreviewMode.DETAIL});
  }
}
