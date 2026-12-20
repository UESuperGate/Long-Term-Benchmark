import http from '@ohos.net.http';
import { HttpReply, HttpTransport } from '../core/WikiModel';
import { CookieJar } from '../core/CookieJar';
import { SecureSessionStorage } from './NativeStorage';
import { DownloadReply, ResourceTransport, DownloadError } from '../core/Offline';
import { trustedResource, resolveResource, canonicalResource } from '../core/Reader';
import util from '@ohos.util';
import { isMathScript } from '../core/MathResources';
import { resourceTransportUrl } from '../core/ResourceTransportOriginConfig';

export class WikiHttp implements HttpTransport, ResourceTransport {
  private anonymous:boolean=false;
  constructor(anonymous:boolean=false){this.anonymous=anonymous;}
  private cookies: CookieJar = new CookieJar();
  private secure: SecureSessionStorage = new SecureSessionStorage();
  private persistence: Promise<void> = Promise.resolve();
  private sessionEpoch:number=0;
  private cancelled:boolean=false;
  private requests:http.HttpRequest[]=[];
  cancel():void {this.cancelled=true;const requests=this.requests;this.requests=[];requests.forEach((request)=>request.destroy());}
  private createRequest():http.HttpRequest {if(this.cancelled)throw new Error('Background work was stopped');const request=http.createHttp();this.requests.push(request);return request;}
  private release(request:http.HttpRequest):void {const index=this.requests.indexOf(request);if(index>=0){this.requests.splice(index,1);request.destroy();}}
  async initialize(directory:string): Promise<void> { this.secure.configure(directory);this.cookies.restore(await this.secure.read()); }
  geoIpCookie(url: string): string {
    return this.cookies.header(url).split('; ').find((cookie: string) => cookie.startsWith('GeoIP='))?.slice(6) || '';
  }
  async clearSession(): Promise<void> { this.sessionEpoch++;this.cookies.clear(); const next=this.persistence.then(()=>this.secure.write('[]'));this.persistence=next.catch(()=>{});await next; }
  async download(url: string): Promise<DownloadReply> {
    return this.downloadAt(canonicalResource(url), 0);
  }
  private async downloadAt(url: string, redirects: number): Promise<DownloadReply> {
    if (!trustedResource(url)) throw new Error('Untrusted article resource');
    const request = this.createRequest();
    try {
      const result = await request.request(resourceTransportUrl(url), { method: http.RequestMethod.GET, header: { 'User-Agent': 'WikipediaHarmonyBaseline/0.2 (Long-Term-Benchmark; source r/50566)' }, expectDataType: http.HttpDataType.ARRAY_BUFFER, connectTimeout: 15000, readTimeout: 30000, usingCache: false, maxRedirects: 0, maxLimit: 32 * 1024 * 1024 });
      const headers = result.header as Record<string, string>; let mime = 'application/octet-stream';
      let location = ''; let retryAfter = 0;
      Object.keys(headers).forEach((key: string) => {
        if (key.toLowerCase() === 'content-type') mime = headers[key].split(';')[0].trim();
        if (key.toLowerCase() === 'location') location = headers[key];
        if (key.toLowerCase() === 'retry-after') { const value = Number(headers[key]); retryAfter = Number.isFinite(value) ? value * 1000 : Math.max(0, Date.parse(headers[key]) - Date.now()); }
      });
      if ([301, 302, 303, 307, 308].includes(result.responseCode) && location && redirects < 5) return this.downloadAt(resolveResource(location, url), redirects + 1);
      if (result.responseCode !== 200) throw new DownloadError('Resource download failed: HTTP ' + result.responseCode + ' ' + url, result.responseCode === 429 || result.responseCode >= 500, Number.isFinite(retryAfter) ? retryAfter : 0, false, result.responseCode===429);
      const bytes = result.result as ArrayBuffer;
      return { bytes, mime, text: mime.includes('css') || mime.includes('json') || isMathScript(url) ? new util.TextDecoder().decodeWithStream(new Uint8Array(bytes)) : '' };
    } catch (error) {
      if (error instanceof DownloadError) throw error;
      throw new DownloadError((error as Error).message, true);
    } finally { this.release(request); }
  }
  async request(url: string, method: string, body: string, language: string = ''): Promise<HttpReply> {
    let target = url;
    for (let count = 0; count < 6; count++) {
      const reply = await this.requestAt(target, method, body, language);
      if (method !== 'GET' || ![301, 302, 303, 307, 308].includes(reply.status) || !reply.location) return reply;
      target = resolveResource(reply.location, target);
    }
    throw new Error('Too many Wikipedia redirects');
  }
  private async requestAt(url: string, method: string, body: string, language: string): Promise<HttpReply> {
    const editorMetric = method === 'GET' &&
      /^https:\/\/wikimedia\.org\/api\/rest_v1\/metrics\/edits\/v3\/per_editor\/[1-9]\d*\/all_page_types\/monthly\/\d{8}\/\d{8}$/.test(url);
    if (!editorMetric && !/^https:\/\/[a-z0-9-]+\.wikipedia\.org\//.test(url) && !/^https:\/\/(www\.wikidata\.org|commons\.wikimedia\.org)\/w\/api\.php(?:\?|$)/.test(url) && !(method==='GET' && /^https:\/\/en\.wiktionary\.org\/api\/rest_v1\/page\/definition\//.test(url)) && !/^http:\/\/(127\.0\.0\.1|10\.0\.2\.2|localhost):\d+\//.test(url)) throw new Error('Untrusted Wikipedia API endpoint');
    const request = this.createRequest();
    const headers: Record<string, string> = { 'User-Agent': 'WikipediaHarmonyBaseline/0.2 (Long-Term-Benchmark; source r/50566)', 'Accept': url.includes('/mobile-html/') ? 'text/html' : 'application/json', 'Content-Type': 'application/x-www-form-urlencoded; charset=UTF-8' };
    if (url.includes('/transform/wikitext/to/mobile-html/')) { headers['Content-Type'] = 'application/json'; headers['Accept'] = 'text/html'; }
    if (url.includes('/api/rest_v1/data/lists')) headers['Content-Type'] = 'application/json';
    if (language) headers['Accept-Language'] = language;
    const anonymous = this.anonymous || editorMetric;
    const epoch=this.sessionEpoch,cookie = anonymous?'':this.cookies.header(url); if (cookie) headers['Cookie'] = cookie;
    try {
      let verb:http.RequestMethod=http.RequestMethod.GET;
      if(method==='POST')verb=http.RequestMethod.POST;else if(method==='PUT')verb=http.RequestMethod.PUT;else if(method==='DELETE')verb=http.RequestMethod.DELETE;else if(method!=='GET')throw new Error('Unsupported Wikipedia request method');
      // Harmony http.request rejects some verbs with empty extraData ("Parameter error").
      const options: http.HttpRequestOptions = {
        method: verb,
        header: headers,
        expectDataType: http.HttpDataType.STRING,
        connectTimeout: 15000,
        readTimeout: 30000,
        usingCache: false,
        maxRedirects: 0,
        maxLimit: 32 * 1024 * 1024,
      };
      if (body) options.extraData = body;
      const result = await request.request(resourceTransportUrl(url), options);
      const responseHeaders = result.header as Record<string, string | string[]>;
      const lines: string[] = []; let location = ''; let date = '';
      Object.keys(responseHeaders).forEach((key: string) => {
        if (key.toLowerCase() === 'location') location = responseHeaders[key] as string;
        if (key.toLowerCase() === 'date') date = responseHeaders[key] as string;
        if (key.toLowerCase() === 'set-cookie') {
          const value = responseHeaders[key]; if (typeof value === 'string') lines.push(value); else value.forEach((v: string) => lines.push(v));
        }
      });
      if(anonymous||epoch!==this.sessionEpoch)lines.length=0;
      lines.forEach((line: string) => this.cookies.accept(url, line));
      if (lines.length) {
        const snapshot = this.cookies.serialize();
        const next = this.persistence.then(() => this.secure.write(snapshot)); this.persistence = next.catch(() => {}); await next;
      }
      return { status: result.responseCode, body: result.result as string, location, date };
    } finally { this.release(request); }
  }
}
