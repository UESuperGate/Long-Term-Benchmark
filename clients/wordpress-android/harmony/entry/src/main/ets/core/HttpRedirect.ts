// Redirect policy for the native HTTP adapter. Credentials remain on one origin.
function origin(url:string):string {
  const parts=/^(https?):\/\/([^\s/?#]+)(?:[/?#][^\s]*)?$/i.exec(url);
  if(!parts||/[\\@%]/.test(parts[2]))return '';
  const scheme=parts[1].toLowerCase();
  let authority=parts[2].toLowerCase();
  if(scheme==='https')authority=authority.replace(/:443$/,'');
  else authority=authority.replace(/:80$/,'');
  return scheme+'://'+authority;
}
export function sameHttpOrigin(left:string,right:string):boolean {
  const value=origin(left);return value!==''&&value===origin(right);
}
export function checkedHttpRedirect(initial:string,current:string,location:string):string {
  const value=location.trim();
  if(!value||/[\s\\]/.test(value))return '';
  const base=/^(https?):\/\/([^/?#]+)([^?#]*)?(\?[^#]*)?(?:#.*)?$/i.exec(current);
  if(!base)return '';
  let next='';
  if(/^https?:\/\//i.test(value))next=value;
  else if(value.startsWith('//'))next=base[1]+':'+value;
  else if(/^[a-z][a-z0-9+.-]*:/i.test(value))return '';
  else if(value.startsWith('#'))next=current.split('#')[0]+value;
  else if(value.startsWith('?'))next=base[1]+'://'+base[2]+(base[3]||'/')+value;
  else {
    const path=value.startsWith('/')?value:(base[3]||'/').replace(/[^/]*$/,'')+value;
    const split=path.search(/[?#]/),pathname=split<0?path:path.substring(0,split),suffix=split<0?'':path.substring(split);
    const parts:string[]=[];
    pathname.split('/').forEach((part:string)=>{if(part==='..')parts.pop();else if(part&&part!=='.')parts.push(part);});
    next=base[1]+'://'+base[2]+'/'+parts.join('/')+(pathname.endsWith('/')&&parts.length?'/':'')+suffix;
  }
  return origin(next)?next:'';
}
export function redirectedHttpMethod(status:number,method:string):string {
  const upper=method.toUpperCase();
  // OkHttp 4.11 HttpMethod redirects every body-capable method except PROPFIND to GET.
  if(status!==307&&status!==308&&upper!=='GET'&&upper!=='HEAD'&&upper!=='PROPFIND')return 'GET';
  return upper;
}
