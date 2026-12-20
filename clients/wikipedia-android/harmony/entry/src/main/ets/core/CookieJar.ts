export interface Cookie { name: string; value: string; domain: string; hostOnly: boolean; path: string; secure: boolean; expires: number; }
interface Address { host: string; path: string; secure: boolean; }
function address(url: string): Address {
  const match = /^(https?):\/\/([^/:]+)(?::\d+)?([^?#]*)/.exec(url);
  if (!match) throw new Error('Invalid request URL');
  return { host: match[2].toLowerCase(), path: match[3] || '/', secure: match[1] === 'https' };
}
function domainMatches(host: string, domain: string): boolean { return host === domain || host.endsWith('.' + domain); }
export class CookieJar {
  private values: Cookie[] = [];
  restore(text: string): void { this.values = text ? JSON.parse(text) as Cookie[] : []; }
  serialize(): string { return JSON.stringify(this.values); }
  clear(): void { this.values = []; }
  header(url: string, now: number = Date.now()): string {
    const a = address(url);
    return this.values.filter((c) => (!c.expires || c.expires > now) && (!c.secure || a.secure) && (c.hostOnly ? c.domain === a.host : domainMatches(a.host, c.domain)) &&
      (a.path === c.path || (a.path.startsWith(c.path) && (c.path.endsWith('/') || a.path[c.path.length] === '/'))))
      .sort((x, y) => y.path.length - x.path.length).map((c) => c.name + '=' + c.value).join('; ');
  }
  accept(url: string, line: string, now: number = Date.now()): void {
    const a = address(url); const parts = line.split(';'); const at = parts[0].indexOf('=');
    if (at < 1) return;
    const cookie: Cookie = { name: parts[0].slice(0, at).trim(), value: parts[0].slice(at + 1).trim(), domain: a.host, hostOnly: true,
      path: a.path.slice(0, a.path.lastIndexOf('/') + 1) || '/', secure: false, expires: 0 };
    let maxAge: number | null = null;
    for (const item of parts.slice(1)) {
      const eq = item.indexOf('='); const key = (eq < 0 ? item : item.slice(0, eq)).trim().toLowerCase(); const value = eq < 0 ? '' : item.slice(eq + 1).trim();
      if (key === 'domain') {
        const domain = value.replace(/^\./, '').toLowerCase();
        if (!domain.includes('.') || !domainMatches(a.host, domain)) return;
        cookie.domain = domain; cookie.hostOnly = false;
      } else if (key === 'path' && value.startsWith('/')) cookie.path = value;
      else if (key === 'secure') cookie.secure = true;
      else if (key === 'max-age' && /^-?\d+$/.test(value)) maxAge = Number(value);
      else if (key === 'expires' && Number.isFinite(Date.parse(value))) cookie.expires = Date.parse(value);
    }
    if (cookie.secure && !a.secure) return;
    if (maxAge !== null) cookie.expires = maxAge <= 0 ? 1 : now + maxAge * 1000;
    this.values = this.values.filter((c) => !(c.name === cookie.name && c.domain === cookie.domain && c.path === cookie.path));
    if (!cookie.expires || cookie.expires > now) this.values.push(cookie);
  }
}
