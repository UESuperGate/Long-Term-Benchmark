/** Explicit integration-only external HTTP boundary; production keeps URLs intact. */
export const RESOURCE_TRANSPORT_ORIGIN_OVERRIDE:string='';
export function resourceTransportUrl(url:string):string {
  if(!RESOURCE_TRANSPORT_ORIGIN_OVERRIDE)return url;
  if(!/^http:\/\/(127\.0\.0\.1|10\.0\.2\.2|localhost):\d+$/.test(RESOURCE_TRANSPORT_ORIGIN_OVERRIDE))throw new Error('Resource integration origin must be loopback');
  return RESOURCE_TRANSPORT_ORIGIN_OVERRIDE+'/fetch?url='+encodeURIComponent(url);
}
