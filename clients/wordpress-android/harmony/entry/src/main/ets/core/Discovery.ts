import { HttpReply, HttpTransport, siteEndpoint } from './WordPress';
import { rpcArray, rpcRequest, rpcResponse } from './XmlRpc';
export interface DiscoveryTransport extends HttpTransport {get(url:string):Promise<HttpReply>;}
export interface DiscoveredSite {endpoint:string;methods:string[];}
// Pinned FluxC DiscoveryUtils.validateListMethodsResponse required methods.
export const requiredMethods=['wp.getProfile','wp.getUsersBlogs','wp.getPage','wp.getCommentStatusList','wp.newComment','wp.editComment','wp.deleteComment','wp.getComments','wp.getComment','wp.getOptions','wp.uploadFile','wp.newCategory','wp.getTags','wp.getCategories','wp.editPage','wp.deletePage','wp.newPage','wp.getPages'];
export function siteAddress(value:string):string {
  let address=value.trim().replace(/[\r\n]/g,'');if(!/^[a-z][\w+.-]*:\/\//i.test(address))address='https://'+address;
  if(!/^https?:\/\/[^\s\/?#@]+(?:[/?][^\s#]*)?$/.test(address))throw new Error('Enter a valid HTTP or HTTPS site address');
  for(const marker of ['wp-login.php','/wp-admin','/wp-content','/xmlrpc.php?rsd']){const at=address.indexOf(marker);if(at>=0)address=address.slice(0,at);}
  return address.replace(/\/+$/,'');
}
export function discoveryUrl(base:string,reference:string):string {
  const value=reference.replace(/&amp;/g,'&').trim();let result:string;
  if(/^https?:\/\//.test(value))result=value;
  else if(value.startsWith('//'))result=base.split(':')[0]+':'+value;
  else {
    const parsed=/^(https?:\/\/[^/]+)(\/.*)?$/.exec(base);if(!parsed||/^[\w+.-]+:/.test(value))throw new Error('Unsupported discovery link');
    const relative=value.startsWith('/')?value:((parsed[2]||'/').split('?')[0].replace(/[^/]*$/,'')+value),parts:string[]=[];
    relative.split('/').forEach(part=>{if(part==='..')parts.pop();else if(part&&part!=='.')parts.push(part);});result=parsed[1]+'/'+parts.join('/');
  }
  if(!/^https?:\/\/[^\s\/?#@]+(?:[/?][^\s#]*)?$/.test(result))throw new Error('Unsupported discovery link');
  if(base.startsWith('https://')&&result.startsWith('http://'))throw new Error('Site discovery refused an insecure redirect');return result;
}
function attributes(tag:string):Record<string,string> {
  const result:Record<string,string>={};const expression=/([\w:-]+)\s*=\s*(["'])([\s\S]*?)\2/g;let match:RegExpExecArray|null;
  while((match=expression.exec(tag))!==null)result[match[1].toLowerCase()]=match[3];return result;
}
export async function discoverSite(transport:DiscoveryTransport,input:string):Promise<DiscoveredSite> {
  const address=siteAddress(input);let lastError='No WordPress XML-RPC endpoint was found';const tried:string[]=[];
  async function verify(endpoint:string):Promise<DiscoveredSite|null> {
    if(tried.includes(endpoint))return null;tried.push(endpoint);
    try{const reply=await transport.request(endpoint,rpcRequest('system.listMethods',[]));
      if(reply.status===401)throw new Error('This site requires HTTP authentication');
      if(reply.status<200||reply.status>=300){lastError='Site discovery failed: HTTP '+reply.status;return null;}
      const methods=rpcArray(rpcResponse(reply.body)).map(String),missing=requiredMethods.filter(name=>!methods.includes(name));
      if(missing.length){lastError='This site is missing required XML-RPC methods: '+missing.join(', ');return null;}return {endpoint,methods};
    }catch(error){lastError=(error as Error).message;return null;}
  }
  async function get(url:string,depth:number=0):Promise<HttpReply> {
    if(depth>5)throw new Error('Too many site redirects');const reply=await transport.get(url);
    if([301,302,303,307,308].includes(reply.status)&&reply.location)return get(discoveryUrl(url,reply.location),depth+1);
    if(reply.status!==200)throw new Error('Site discovery failed: HTTP '+reply.status);return {...reply,url};
  }
  const direct=await verify(siteEndpoint(address));if(direct)return direct;
  const page=await get(address).catch((error:Error)=>{throw new Error(lastError+'; '+error.message);}),base=page.url || address;
  for(const tag of page.body.match(/<link\b[^>]*>/gi)||[]){const attrs=attributes(tag);if(!attrs.href)continue;
    if(attrs.rel?.toLowerCase()==='pingback'){const found=await verify(discoveryUrl(base,attrs.href));if(found)return found;}
    if(attrs.rel?.toLowerCase()==='edituri'){
      const rsd=await get(discoveryUrl(base,attrs.href));
      for(const api of rsd.body.match(/<api\b[^>]*>/gi)||[]){const info=attributes(api);if(info.name?.toLowerCase()==='wordpress'&&info.apilink){const found=await verify(discoveryUrl(rsd.url||base,info.apilink));if(found)return found;}}
    }
  }
  throw new Error(lastError);
}
