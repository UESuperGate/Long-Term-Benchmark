import { RpcValue, RpcStruct, RpcBinary, rpcArray, rpcObject, rpcRequest, rpcResponse } from './XmlRpc';
export interface Site {id:string;name:string;url:string;endpoint:string;administrator:boolean;}
export interface Credentials {endpoint:string;username:string;password:string;}
export interface HttpReply {status:number;body:string;location?:string;url?:string;headers?:Record<string,string>;cookies?:string[];}
export interface HttpTransport {request(url:string,body:string):Promise<HttpReply>;}
export function siteEndpoint(value:string):string {
  const url=value.trim().replace(/\/+$/,'');
  if(!/^https?:\/\/[^\s\/?#@]+(?:\/[^\s#]*)?$/.test(url))throw new Error('Enter a complete HTTP or HTTPS site address');
  return url.includes('/xmlrpc.php')?url:url.split('?')[0]+'/xmlrpc.php';
}
export class WordPress {
  constructor(private http:HttpTransport,private credentials:Credentials){siteEndpoint(credentials.endpoint);if(!credentials.username || !credentials.password)throw new Error('Enter your username and password');}
  async call(method:string,parameters:RpcValue[]):Promise<RpcValue>{
    const result=await this.http.request(siteEndpoint(this.credentials.endpoint),rpcRequest(method,parameters));
    if(result.status<200||result.status>=300)throw new Error('WordPress request failed: HTTP '+result.status);return rpcResponse(result.body);
  }
  private auth(site:string):RpcValue[]{return [site,this.credentials.username,this.credentials.password];}
  async sites():Promise<Site[]>{
    return rpcArray(await this.call('wp.getUsersBlogs',[this.credentials.username,this.credentials.password])).map(value=>{const item=rpcObject(value);return {id:String(item.blogid),name:String(item.blogName || ''),url:String(item.url || ''),endpoint:siteEndpoint(String(item.xmlrpc || this.credentials.endpoint)),administrator:item.isAdmin===true};});
  }
  async posts(site:string,type:string='post',offset:number=0,status:string='',search:string=''):Promise<RpcStruct[]>{
    if(!Number.isSafeInteger(offset)||offset<0)throw new Error('Invalid post offset');const filter:RpcStruct={post_type:type,number:20,offset,orderby:'date',order:'DESC'};if(status)filter.post_status=status;
    if(search.trim())filter.s=search.trim();
    return rpcArray(await this.call('wp.getPosts',this.auth(site).concat([filter]))).map(rpcObject);
  }
  async post(site:string,id:string):Promise<RpcStruct>{return rpcObject(await this.call('wp.getPost',this.auth(site).concat([id])));}
  async createPost(site:string,content:RpcStruct):Promise<string>{return String(await this.call('wp.newPost',this.auth(site).concat([content])));}
  async editPost(site:string,id:string,content:RpcStruct):Promise<void>{if(await this.call('wp.editPost',this.auth(site).concat([id,content]))!==true)throw new Error('Post update was not confirmed');}
  async deletePost(site:string,id:string):Promise<void>{if(await this.call('wp.deletePost',this.auth(site).concat([id]))!==true)throw new Error('Post deletion was not confirmed');}
  async comments(site:string,offset:number=0,status:string=''):Promise<RpcStruct[]>{
    if(!Number.isSafeInteger(offset)||offset<0)throw new Error('Invalid comment offset');
    if(!['','approve','hold','spam','trash'].includes(status))throw new Error('Invalid comment filter');
    const filter:RpcStruct={number:20,offset};if(status)filter.status=status;return rpcArray(await this.call('wp.getComments',this.auth(site).concat([filter]))).map(rpcObject);
  }
  async comment(site:string,id:string):Promise<RpcStruct>{return rpcObject(await this.call('wp.getComment',this.auth(site).concat([id])));}
  async editComment(site:string,id:string,content:RpcStruct):Promise<void>{if(await this.call('wp.editComment',this.auth(site).concat([id,content]))!==true)throw new Error('Comment update was not confirmed');}
  async createComment(site:string,post:string,content:RpcStruct):Promise<string>{return String(await this.call('wp.newComment',this.auth(site).concat([post,content])));}
  async deleteComment(site:string,id:string):Promise<void>{if(await this.call('wp.deleteComment',this.auth(site).concat([id]))!==true)throw new Error('Comment deletion was not confirmed');}
  async media(site:string,offset:number=0,mime:string=''):Promise<RpcStruct[]>{
    if(!Number.isSafeInteger(offset)||offset<0)throw new Error('Invalid media offset');
    if(mime && !/^[a-z]+(?:\/[a-z0-9.+-]+)?$/.test(mime))throw new Error('Invalid media type');
    const filter:RpcStruct={number:20,offset};if(mime)filter.mime_type=mime;
    return rpcArray(await this.call('wp.getMediaLibrary',this.auth(site).concat([filter]))).map(rpcObject);
  }
  async mediaItem(site:string,id:string):Promise<RpcStruct>{return rpcObject(await this.call('wp.getMediaItem',this.auth(site).concat([id])));}
  async upload(site:string,name:string,mime:string,base64:string):Promise<RpcStruct>{return rpcObject(await this.call('wp.uploadFile',this.auth(site).concat([{name,type:mime,bits:new RpcBinary(base64),overwrite:false}])));}
  async taxonomies(site:string):Promise<RpcStruct[]>{return rpcArray(await this.call('wp.getTaxonomies',this.auth(site))).map(rpcObject);}
  async terms(site:string,taxonomy:string):Promise<RpcStruct[]>{return rpcArray(await this.call('wp.getTerms',this.auth(site).concat([taxonomy,{number:100}]))).map(rpcObject);}
  async options(site:string):Promise<RpcStruct>{return rpcObject(await this.call('wp.getOptions',this.auth(site)));}
  async profile(site:string):Promise<RpcStruct>{return rpcObject(await this.call('wp.getProfile',this.auth(site)));}
}
