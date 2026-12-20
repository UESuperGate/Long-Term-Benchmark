// Preserve ordinary HTTPS validation and the frozen Android/SDK's explicit
// numeric-loopback HTTP development path. No certificate verifier is disabled.
export function isLoopbackHomeserver(value:string):boolean {
  const match=/^http:\/\/127\.0\.0\.1:([0-9]{1,5})$/.exec(value);
  if(!match)return false;
  const port=Number(match[1]);return port>0&&port<=65535;
}

export function isPermittedHomeserver(value:string):boolean {
  return /^https:\/\/[a-zA-Z0-9.-]+(?::\d+)?$/.test(value)||isLoopbackHomeserver(value);
}

export function isLoopbackBrowserAddress(value:string):boolean {
  if(/[\s#]/.test(value)||!value.startsWith('http://127.0.0.1:'))return false;
  const path=value.indexOf('/',17);
  return path!==-1&&isLoopbackHomeserver(value.substring(0,path));
}
