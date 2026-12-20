import { ReaderPostDocument } from '../core/ReaderPost';
import { NativeReaderImages } from './ReaderImages';
import { RcpByteReply } from './RcpHttp';

export function readerImageResponse(images:NativeReaderImages|null,post:ReaderPostDocument|null,url:string,active:()=>boolean):WebResourceResponse|null {
  if(!active()){
    // A queued callback from a closed/account-changed Web must not start a
    // new bearer request or fall through to a normal cookie request.
    const closed=new WebResourceResponse();closed.setResponseCode(503);closed.setReasonMessage('Closed');closed.setResponseData('');closed.setResponseIsReady(true);return closed;
  }
  if(!post||!images||!images.eligible(post,url))return null;
  const response=new WebResourceResponse();response.setResponseIsReady(false);
  images.fetch(post,url).then((reply:RcpByteReply)=>{
    if(!active())throw new Error('The Reader page closed');
    const key=Object.keys(reply.headers).find((value:string)=>value.toLowerCase()==='content-type');
    const mime=key?reply.headers[key].split(';')[0]:'application/octet-stream';
    response.setResponseMimeType(mime);response.setResponseEncoding('');response.setResponseCode(reply.status);response.setReasonMessage('OK');
    response.setResponseData(reply.body.buffer as ArrayBuffer);response.setResponseIsReady(true);
  }).catch(()=>{if(!active())return;response.setResponseCode(503);response.setReasonMessage('Unavailable');response.setResponseData('');response.setResponseIsReady(true);});
  return response;
}
