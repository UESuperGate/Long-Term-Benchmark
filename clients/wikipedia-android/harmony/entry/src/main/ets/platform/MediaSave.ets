import { common } from '@kit.AbilityKit';
import picker from '@ohos.file.picker';
import fs from '@ohos.file.fs';

// The system picker grants access only to the destination chosen by the user.
// Preserve the fetched original bytes (including animation and embedded metadata).
export class MediaSave {
  static async saveFromPath(context:common.UIAbilityContext,filename:string,path:string):Promise<boolean> {
    const destinations=await new picker.DocumentViewPicker(context).save({newFileNames:[filename]});
    if(!destinations.length)return false;
    const source=await fs.open(path,fs.OpenMode.READ_ONLY);
    try{
      const destination=await fs.open(destinations[0],fs.OpenMode.WRITE_ONLY|fs.OpenMode.TRUNC);
      try{
        const size=fs.statSync(source.fd).size,buffer=new ArrayBuffer(65536);let offset=0;
        while(offset<size){
          const count=await fs.read(source.fd,buffer,{offset,length:Math.min(buffer.byteLength,size-offset)});
          if(count<=0)throw new Error('The downloaded media file is incomplete');
          let written=0;
          while(written<count){const copied=await fs.write(destination.fd,buffer.slice(written,count));if(copied<=0)throw new Error('Media file could not be saved');written+=copied;}
          offset+=count;
        }
        await fs.fsync(destination.fd);
      }finally{await fs.close(destination);}
    }finally{await fs.close(source);}
    return true;
  }
  static async save(context:common.UIAbilityContext,filename:string,bytes:ArrayBuffer):Promise<boolean> {
    const destinations=await new picker.DocumentViewPicker(context).save({newFileNames:[filename]});
    if(!destinations.length)return false;
    const file=await fs.open(destinations[0],fs.OpenMode.WRITE_ONLY|fs.OpenMode.TRUNC);
    try{
      let offset=0;
      while(offset<bytes.byteLength){
        const count=await fs.write(file.fd,bytes.slice(offset));
        if(count<=0)throw new Error('Media file could not be saved');
        offset+=count;
      }
      await fs.fsync(file.fd);
    }finally{await fs.close(file);}
    return true;
  }
}
