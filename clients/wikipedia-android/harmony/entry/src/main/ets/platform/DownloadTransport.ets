import connection from '@ohos.net.connection';
import { ResourceTransport, DownloadReply, DownloadError } from '../core/Offline';
import { WikiHttp } from './WikiHttp';
import { common } from '@kit.AbilityKit';
import { ArticleResourceAgent } from './ArticleResourceAgent';
import { canonicalResource } from '../core/Reader';

export class DownloadTransport implements ResourceTransport {
  private http: WikiHttp;
  private agent:ArticleResourceAgent|null=null;
  wifiOnly: boolean;
  private forcedUrls:string[]=[];
  constructor(http: WikiHttp, wifiOnly: boolean = false, context:common.Context|null=null) {
    this.http = http; this.wifiOnly = wifiOnly;
    if(context)this.agent=new ArticleResourceAgent(context,http,(forcedSave:boolean)=>this.checkNetwork(forcedSave));
  }
  async open():Promise<void> {if(this.agent)await this.agent.open();}
  async prepare(urls:string[]):Promise<void> {if(this.agent){this.agent.wifiOnly=this.wifiOnly;await this.agent.prepare(urls);}}
  async committed(url:string):Promise<void> {if(this.agent)await this.agent.committed(url);}
  async retain(urls:string[],forcedUrls:string[]=[]):Promise<void> {
    this.forcedUrls=forcedUrls.map((url)=>canonicalResource(url));
    if(this.agent){this.agent.wifiOnly=this.wifiOnly;await this.agent.retain(urls,this.forcedUrls);}
  }
  async retry(urls:string[]):Promise<void> {if(this.agent)await this.agent.retry(urls);}
  async pause():Promise<void> {if(this.agent)await this.agent.pause();}
  resume():void {if(this.agent)this.agent.resume();}
  async isOnWifi():Promise<boolean> {
    if(!await connection.hasDefaultNet())return false;
    const capabilities=await connection.getNetCapabilities(await connection.getDefaultNet());
    return capabilities.bearerTypes.includes(connection.NetBearType.BEARER_WIFI);
  }
  async checkNetwork(forcedSave:boolean=false):Promise<void> {
    if (!await connection.hasDefaultNet()) throw new DownloadError('Waiting for a network connection', true, 60000, true);
    if (this.wifiOnly && !forcedSave) {
      const capabilities = await connection.getNetCapabilities(await connection.getDefaultNet());
      if (!capabilities.bearerTypes.includes(connection.NetBearType.BEARER_WIFI)) throw new DownloadError('Waiting for Wi-Fi', true, 60000, true);
    }
  }
  async download(url: string): Promise<DownloadReply> {
    if(this.agent){this.agent.wifiOnly=this.wifiOnly;return this.agent.download(url);}
    await this.checkNetwork(this.forcedUrls.includes(canonicalResource(url)));
    return this.http.download(url);
  }
}
