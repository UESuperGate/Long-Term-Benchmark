import fs from '@ohos.file.fs';
import util from '@ohos.util';
import { DraftStorage } from '../core/Drafts';
export class NativeDrafts implements DraftStorage {
  private path:string;
  constructor(path:string){this.path=path;}
  async read():Promise<string>{return fs.accessSync(this.path)?fs.readTextSync(this.path):'';}
  async write(value:string):Promise<void>{
    const bytes=new util.TextEncoder().encodeInto(value),file=fs.openSync(this.path+'.tmp',fs.OpenMode.READ_WRITE|fs.OpenMode.CREATE|fs.OpenMode.TRUNC);
    try{let position=0;while(position<bytes.length){const count=fs.writeSync(file.fd,bytes.slice(position).buffer);if(count<=0)throw new Error('The local draft could not be saved');position+=count;}fs.fsyncSync(file.fd);}finally{fs.closeSync(file);}
    fs.renameSync(this.path+'.tmp',this.path);
  }
}
