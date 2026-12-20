import worker, { MessageEvents } from '@ohos.worker';
import { ReaderPostDocument } from '../core/ReaderPost';
import { ReaderShellResources } from '../core/ReaderPresentation';
import { ReaderRenderRequest, ReaderRenderResult } from '../core/ReaderRendering';

export class NativeReaderRenderer {
  private generation:number=0;
  private active:worker.ThreadWorker|null=null;
  private pending:((reason:Error)=>void)|null=null;
  cancel():void {
    this.generation++;
    const thread=this.active;this.active=null;
    if(thread){try{thread.terminate();}catch(error){}}
    const reject=this.pending;this.pending=null;
    if(reject)reject(new Error('The Reader navigation changed'));
  }
  render(post:ReaderPostDocument,resources:ReaderShellResources):Promise<ReaderRenderResult> {
    this.cancel();
    const id=this.generation;
    return new Promise<ReaderRenderResult>((resolve,reject)=>{
      const thread=new worker.ThreadWorker('entry/ets/workers/ReaderWorker.ets',{name:'WordPressReader'});
      this.active=thread;this.pending=reject;
      const finish=():void=>{
        if(id!==this.generation||this.active!==thread)return;
        this.active=null;this.pending=null;try{thread.terminate();}catch(error){}
      };
      thread.onmessage=(event:MessageEvents):void=>{
        if(id!==this.generation)return;
        const result=event.data as ReaderRenderResult;
        if(result.id!==id)return;
        finish();
        if(result.error)reject(new Error(result.error));else resolve(result);
      };
      thread.onerror=():void=>{finish();reject(new Error('Could not render this post. Please try again.'));};
      try{const request:ReaderRenderRequest={id,post,resources};thread.postMessage(request);}
      catch(error){finish();reject(error as Error);}
    });
  }
}
