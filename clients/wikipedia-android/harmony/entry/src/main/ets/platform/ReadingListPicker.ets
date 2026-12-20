import picker from '@ohos.file.picker';
import fs from '@ohos.file.fs';
import util from '@ohos.util';
import { common } from '@kit.AbilityKit';

export class ReadingListPicker {
  static async save(context:common.UIAbilityContext,text:string):Promise<boolean> {
    const dialog=new picker.DocumentViewPicker(context);
    const options:picker.DocumentSaveOptions={newFileNames:['Wikipedia reading lists.json'],fileSuffixChoices:['JSON|.json']};
    const files=await dialog.save(options);if(!files.length)return false;
    const file=fs.openSync(files[0],fs.OpenMode.WRITE_ONLY|fs.OpenMode.TRUNC);
    try {
      const bytes=new util.TextEncoder().encodeInto(text);let offset=0;
      while(offset<bytes.length){const count=fs.writeSync(file.fd,bytes.slice(offset).buffer);if(count<=0)throw new Error('Could not finish writing reading lists');offset+=count;}
      fs.fsyncSync(file.fd);
    } finally {fs.closeSync(file);}
    return true;
  }
  static async read(context:common.UIAbilityContext):Promise<string> {
    const dialog=new picker.DocumentViewPicker(context);
    const options:picker.DocumentSelectOptions={fileSuffixFilters:['JSON|.json'],maxSelectNumber:1};
    const files=await dialog.select(options);if(!files.length)return '';
    const file=fs.openSync(files[0],fs.OpenMode.READ_ONLY);
    try {
      const size=fs.statSync(file.fd).size;
      if(size>32*1024*1024)throw new Error('Reading-list file exceeds 32 MiB');
      const bytes=new Uint8Array(size);let offset=0;
      while(offset<size){const part=new ArrayBuffer(size-offset),count=fs.readSync(file.fd,part);if(count<=0)throw new Error('Reading-list file ended unexpectedly');bytes.set(new Uint8Array(part,0,count),offset);offset+=count;}
      return new util.TextDecoder('utf-8',{fatal:true}).decodeToString(bytes);
    } finally {fs.closeSync(file);}
  }
}
