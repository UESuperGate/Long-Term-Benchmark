import photoAccessHelper from '@ohos.file.photoAccessHelper';
import picker from '@ohos.file.picker';
import common from '@ohos.app.ability.common';
import fileUri from '@ohos.file.fileuri';
import fs from '@ohos.file.fs';
import util from '@ohos.util';
import { mediaMime } from '../core/Content';
import { MAX_UPLOAD_BATCH_SIZE, UploadFile } from '../core/UploadQueue';
export async function pickPhotosAndVideos():Promise<UploadFile[]> {
  const options=new photoAccessHelper.PhotoSelectOptions();
  options.MIMEType=photoAccessHelper.PhotoViewMIMETypes.IMAGE_VIDEO_TYPE;
  options.maxSelectNumber=MAX_UPLOAD_BATCH_SIZE;
  const selected=await new photoAccessHelper.PhotoViewPicker().select(options);
  return readPickedFiles(selected.photoUris);
}

export async function pickMediaFiles(context:common.UIAbilityContext):Promise<UploadFile[]> {
  const options=new picker.DocumentSelectOptions();
  options.maxSelectNumber=MAX_UPLOAD_BATCH_SIZE;
  return readPickedFiles(await new picker.DocumentViewPicker(context).select(options));
}

async function readPickedFiles(uris:string[]):Promise<UploadFile[]> {
  const media:UploadFile[]=[];
  for(const uri of uris)media.push(await readPickedMedia(uri));
  return media;
}

async function readPickedMedia(uri:string):Promise<UploadFile> {
  const name=new fileUri.FileUri(uri).name,mime=mediaMime(name);if(!mime)throw new Error('This media format is not supported');
  const file=await fs.open(uri,fs.OpenMode.READ_ONLY);
  try{const size=(await fs.stat(file.fd)).size;if(size<=0)throw new Error('The selected file is empty');if(size>32*1024*1024)throw new Error('Choose a file smaller than 32 MB');
    const bytes=new Uint8Array(size);let position=0;
    while(position<size){const buffer=new ArrayBuffer(Math.min(1024*1024,size-position));const count=await fs.read(file.fd,buffer);if(count<=0)throw new Error('The selected file could not be read completely');bytes.set(new Uint8Array(buffer,0,count),position);position+=count;}
    return {name,mime,base64:new util.Base64Helper().encodeToStringSync(bytes)};
  }finally{await fs.close(file);}
}
