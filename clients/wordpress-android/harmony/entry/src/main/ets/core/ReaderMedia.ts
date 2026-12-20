export interface ReaderPrivateImage {eligible:boolean;requestedUrl:string;attachBearer:boolean;}
function removeQuery(value:string):string{
  const question=value.indexOf('?'),fragment=value.indexOf('#');
  return question<0||(fragment>=0&&fragment<question)?value:value.slice(0,question)+(fragment<0?'':value.slice(fragment));
}
// Exact Utils3.10 image extensions/Atomic proxy condition. Fragment remains
// after clearQuery, and host case is preserved like java.net.URL.getHost.
export function readerImageUrl(value:string):boolean{
  if(!value)return false;const cleaned=removeQuery(value.toLowerCase());
  return (cleaned.startsWith('https://public-api.wordpress.com/wpcom/v2/sites/')&&cleaned.endsWith('/atomic-auth-proxy/file'))||
    cleaned.endsWith('jpg')||cleaned.endsWith('jpeg')||cleaned.endsWith('gif')||cleaned.endsWith('png');
}
export function readerPrivateImage(url:string,privateSite:boolean,blogHttps:boolean,tokenPresent:boolean):ReaderPrivateImage{
  const eligible=privateSite&&blogHttps&&readerImageUrl(url);
  const requestedUrl=eligible&&url.startsWith('http:')?'https:'+url.slice(5):url;
  const parts=/^([a-z][a-z0-9+.-]*):\/\/([^/?#]*)/i.exec(requestedUrl);
  const authority=parts?parts[2].slice(parts[2].lastIndexOf('@')+1):'';
  const host=authority.startsWith('[')?authority.split(']')[0]+']':authority.replace(/:[0-9]*$/,'');
  return {eligible,requestedUrl,attachBearer:eligible&&tokenPresent&&!!parts&&parts[1].toLowerCase()==='https'&&
    (host==='wordpress.com'||host.endsWith('.wordpress.com'))};
}
