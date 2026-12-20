import worker, { MessageEvents } from '@ohos.worker';
import { ReaderRenderRequest, ReaderRenderResult } from '../core/ReaderRendering';
import { readerPostSource, readerPostBodyStage, readerHtmlShell } from '../core/ReaderPresentation';
import { nativeReaderBidi } from '../platform/ReaderBidi';

// Original Android renders posts off the main thread. Complete source parsers
// and native Bidi run here so long posts cannot monopolize the UI callback.
worker.workerPort.onmessage=(event:MessageEvents):void=>{
  const request=event.data as ReaderRenderRequest;
  const result:ReaderRenderResult={id:request.id,title:'',excerpt:'',usesExcerpt:false,html:'',icuVersion:'',error:''};
  try{
    const source=readerPostSource(request.post);
    const body=readerPostBodyStage(request.post);
    const bidi=nativeReaderBidi(body);
    request.resources.rtlOrMixed=bidi.rtlOrMixed;
    result.title=source.title;result.excerpt=source.excerpt;result.usesExcerpt=source.usesExcerpt;
    result.icuVersion=bidi.icuVersion;result.html=readerHtmlShell(body,request.resources);
  }catch(error){result.error='Could not render this post. Please try again.';}
  worker.workerPort.postMessage(result);
};
