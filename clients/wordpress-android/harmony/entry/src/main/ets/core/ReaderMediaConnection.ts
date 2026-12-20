import { sameHttpOrigin } from './HttpRedirect';
export interface RcpConnectionOptions {proxyUrl:string;certificateAuthorityPem:string;}

export interface ReaderMediaConnectionProfile {origin:string;proxyUrl:string;certificateAuthorityPem:string;}
export function readerMediaConnection(url:string,profile:ReaderMediaConnectionProfile):RcpConnectionOptions|undefined {
  if(!profile.origin&&!profile.proxyUrl&&!profile.certificateAuthorityPem)return undefined;
  const proxy=/^http:\/\/127\.0\.0\.1:([1-9][0-9]{0,4})$/.exec(profile.proxyUrl);
  if(!proxy||Number(proxy[1])>65535||!/^https:\/\/[^/?#@\s]+\/?$/.test(profile.origin)||!sameHttpOrigin(profile.origin,profile.origin)||
    !profile.certificateAuthorityPem.startsWith('-----BEGIN CERTIFICATE-----')||!profile.certificateAuthorityPem.includes('-----END CERTIFICATE-----')||profile.certificateAuthorityPem.includes('PRIVATE KEY')){
    throw new Error('Incomplete controlled Reader media connection assembly');
  }
  // A declared fixture changes only its exact logical media origin. Other
  // legitimate CDN/media requests retain normal system networking and trust.
  return sameHttpOrigin(url,profile.origin)?{proxyUrl:profile.proxyUrl,certificateAuthorityPem:profile.certificateAuthorityPem}:undefined;
}
