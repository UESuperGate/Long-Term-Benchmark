import fs from '@ohos.file.fs';
import { BusinessError } from '@ohos.base';

// A process-independent lease covers both the queue index and resource GC.
// Process death releases the kernel lock; the durable queue resumes its work.
export class DownloadLease {
  private file: fs.File | null = null;
  private directory:string='';
  private owner:string;
  constructor(owner:string='foreground') {this.owner=owner;}
  private record(event:string):void {
    try {
      const path=this.directory+'/download-lease-events.jsonl';
      const truncate=fs.accessSync(path) && fs.statSync(path).size>32768;
      const log=fs.openSync(path,fs.OpenMode.READ_WRITE|fs.OpenMode.CREATE|(truncate?fs.OpenMode.TRUNC:fs.OpenMode.APPEND));
      try{fs.writeSync(log.fd,JSON.stringify({at:Date.now(),owner:this.owner,event})+'\n');fs.fsyncSync(log.fd);}finally{fs.closeSync(log);}
    }catch(error){console.warn('Wikipedia queue lease observation unavailable');}
  }
  tryAcquire(directory:string):boolean {
    if(this.file)throw new Error('Download lease is already held');
    const file=fs.openSync(directory+'/downloads.lock',fs.OpenMode.READ_WRITE|fs.OpenMode.CREATE);
    try{file.tryLock(true);this.file=file;this.directory=directory;this.record('acquired');return true;}
    catch(error){
      fs.closeSync(file);
      const code=(error as BusinessError).code;
      // Native nonblocking contention is EAGAIN on this target (13900010).
      // Older FileIO implementations also expose EWOULDBLOCK (13900034).
      if(code===13900010 || code===13900034)return false;
      throw error as Error;
    }
  }
  async acquire(directory: string): Promise<void> {
    if (this.file) throw new Error('Download lease is already held');
    const file = fs.openSync(directory + '/downloads.lock', fs.OpenMode.READ_WRITE | fs.OpenMode.CREATE);
    try { await file.lock(true); this.file = file; this.directory=directory;this.record('acquired'); }
    catch (error) { fs.closeSync(file); throw error as Error; }
  }
  release(): void {
    if (!this.file) return;
    const file = this.file; this.file = null;
    try { file.unlock(); } finally { fs.closeSync(file); }
    this.record('released');
  }
}
