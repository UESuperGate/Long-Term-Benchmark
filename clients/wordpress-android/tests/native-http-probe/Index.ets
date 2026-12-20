import http from '@ohos.net.http';
import { rcp } from '@kit.RemoteCommunicationKit';
import { BusinessError } from '@ohos.base';
import common from '@ohos.app.ability.common';
import { NativeDrafts } from '../platform/NativeDrafts';
import { WordPressHttp } from '../platform/WordPressHttp';
import { rcpHttpNoRedirect } from '../platform/RcpHttp';

interface ProbeCase {
  mode:string;status:number;errorCode:number;responseCode:number;
  callbackResponse:string;headers:string[];body:string;
}
interface ProbeReport {completed:boolean;cases:ProbeCase[];fullClientParity:boolean;}

@Entry
@Component
struct Index {
  @State private state:string='Ready';
  private running:boolean=false;
  private async raw(mode:string,status:number):Promise<ProbeCase> {
    const record:ProbeCase={mode,status,errorCode:0,responseCode:0,callbackResponse:'',headers:[],body:''};
    const request=http.createHttp();
    request.on('headersReceive',(headers:Object):void=>{record.headers.push(JSON.stringify(headers));});
    const url='http://127.0.0.1:18788/probe/start/'+mode+'/'+status;
    const options:http.HttpRequestOptions={method:http.RequestMethod.POST,extraData:'public-probe-body',
      header:{'Content-Type':'text/plain'},maxRedirects:0,usingCache:false,
      expectDataType:http.HttpDataType.STRING,connectTimeout:5000,readTimeout:10000};
    try{
      if(mode==='callback'){
        await new Promise<void>((resolve)=>{
          request.request(url,options,(error:BusinessError,response:http.HttpResponse):void=>{
            if(error)record.errorCode=error.code;
            record.callbackResponse=response?JSON.stringify(response):'undefined';
            if(response){record.responseCode=response.responseCode;record.body=String(response.result);}
            resolve();
          });
        });
      }else if(mode==='stream'){
        record.responseCode=await request.requestInStream(url,options);
      }else{
        const response=await request.request(url,options);record.responseCode=response.responseCode;
        record.callbackResponse=JSON.stringify(response);record.body=String(response.result);
      }
    }catch(error){record.errorCode=(error as BusinessError).code||-1;}
    finally{request.destroy();}
    return record;
  }
  private async remote(status:number):Promise<ProbeCase> {
    const record:ProbeCase={mode:'rcp',status,errorCode:0,responseCode:0,callbackResponse:'',headers:[],body:''};
    const session=rcp.createSession({requestConfiguration:{transfer:{autoRedirect:false,
      timeout:{connectMs:5000,transferMs:10000}}}});
    try{
      const response=await session.fetch(new rcp.Request('http://127.0.0.1:18788/probe/start/rcp/'+status,
        'POST',{'Content-Type':'text/plain'},'public-probe-body'));
      record.responseCode=response.statusCode;record.headers.push(JSON.stringify(response.headers));
      record.body=response.toString()||'';
      record.callbackResponse=JSON.stringify({statusCode:response.statusCode,headers:response.headers,
        effectiveUrl:response.effectiveUrl?.toString()||''});
    }catch(error){record.errorCode=(error as BusinessError).code||-1;}
    finally{session.close();}
    return record;
  }
  private async streamed(status:number,limited:boolean):Promise<ProbeCase> {
    const mode=limited?'rcplimit':'rcpstream';
    const record:ProbeCase={mode,status,errorCode:0,responseCode:0,callbackResponse:'',headers:[],body:''};
    try{
      const response=await rcpHttpNoRedirect('http://127.0.0.1:18788/probe/start/'+mode+'/'+status,
        'POST',{'Content-Type':'text/plain'},'public-probe-body',limited?8:65536);
      record.responseCode=response.status;record.headers.push(JSON.stringify(response.headers));
      record.body=response.body;record.callbackResponse=JSON.stringify(response);
    }catch(error){record.errorCode=(error as BusinessError).code||-1;record.callbackResponse=(error as Error).message;}
    return record;
  }
  private async unicode():Promise<ProbeCase> {
    const record:ProbeCase={mode:'rcputf8',status:200,errorCode:0,responseCode:0,callbackResponse:'',headers:[],body:''};
    try{
      const response=await rcpHttpNoRedirect('http://127.0.0.1:18788/probe/text/rcp','GET',{},undefined,65536);
      record.responseCode=response.status;record.body=response.body;
    }catch(error){record.errorCode=(error as BusinessError).code||-1;record.callbackResponse=(error as Error).message;}
    return record;
  }
  private async run():Promise<void> {
    if(this.running)return;this.running=true;this.state='Running';
    const report:ProbeReport={completed:false,cases:[],fullClientParity:false};
    try{
      for(const status of [302,303,307,308]){
        for(const mode of ['promise','callback','stream'])report.cases.push(await this.raw(mode,status));
        report.cases.push(await this.remote(status));
        report.cases.push(await this.streamed(status,false));
        report.cases.push(await this.streamed(status,true));
        const record:ProbeCase={mode:'product',status,errorCode:0,responseCode:0,callbackResponse:'',headers:[],body:''};
        try{
          const response=await new WordPressHttp().exchange('http://127.0.0.1:18788/probe/start/product/'+status,
            'POST',{'Content-Type':'text/plain'},'public-probe-body');
          record.responseCode=response.status;record.callbackResponse=JSON.stringify(response);record.body=response.body;
        }catch(error){record.errorCode=(error as BusinessError).code||-1;}
        report.cases.push(record);
      }
      report.cases.push(await this.unicode());
      report.completed=true;
    }finally{
      const context=getContext(this) as common.UIAbilityContext;
      await new NativeDrafts(context.filesDir+'/http-probe.json').write(JSON.stringify(report));
      this.state=report.completed?'Complete':'Failed';this.running=false;
    }
  }
  build(){Column({space:20}){
    Text('WordPress native HTTP reference').fontSize(22)
    Text(this.state).id('http-reference-state')
    Button('Run public redirect reference').id('http-reference-run').enabled(!this.running)
      .onClick(()=>this.run())
  }.width('100%').height('100%').padding(20)}
}
