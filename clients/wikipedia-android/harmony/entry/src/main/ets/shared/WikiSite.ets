// Shared MediaWiki site rules from Android dataclient/WikiSite.kt.
const BASE_DOMAIN: string = 'wikipedia.org'

export class WikiSite {
  readonly languageCode: string
  readonly authority: string
  readonly scheme: string

  constructor(languageCode: string, authority: string = '', scheme: string = 'https') {
    this.languageCode = languageCode
    this.scheme = scheme
    this.authority = authority.length > 0 ? authority.replace('.m.', '.') :
      languageCode === 'commons' ? 'commons.wikimedia.org' :
      languageCode === 'wikidata' ? 'www.wikidata.org' :
      `${WikiSite.subdomainFor(languageCode)}.${BASE_DOMAIN}`
  }

  static subdomainFor(code: string): string {
    // Language variants share the parent wiki. Android resolves the selected
    // variant through languageState before requesting the site's endpoints.
    switch (code) {
      case 'nb': return 'no'
      case 'be-x-old': return 'be-tarask'
      case 'lzh': return 'zh-classical'
      case 'nan': return 'zh-min-nan'
      case 'yue': return 'zh-yue'
      default: break
    }
    // Only known language variants resolve to a shared parent wiki.
    if (code === 'zh-hans' || code === 'zh-hant' || code === 'zh-cn' || code === 'zh-tw' ||
      code === 'zh-hk' || code === 'zh-mo' || code === 'zh-my' || code === 'zh-sg') return 'zh'
    return code
  }

  static fromUrl(url: string): WikiSite {
    const full: string = url.startsWith('//') ? `https:${url}` :
      url.indexOf('://') >= 0 ? url : `https://${url}`
    const match: RegExpMatchArray | null = full.match(/^([a-z]+):\/\/([^/?#]+)/i)
    if (!match) return new WikiSite('en')
    let authority: string = match[2].replace('.m.', '.')
    const path: string = full.substring(match[0].length)
    if ((authority === BASE_DOMAIN || authority === `www.${BASE_DOMAIN}`) && path.startsWith('/wiki')) {
      authority = `en.${BASE_DOMAIN}`
    }
    const parts: string[] = authority.split('.')
    const code: string = parts.length >= 3 && parts[0] !== 'm' ? parts[0] : ''
    return new WikiSite(code, authority, match[1].toLowerCase())
  }

  origin(): string { return `${this.scheme}://${this.authority}` }
  apiUrl(): string { return `${this.origin()}/w/api.php` }
  restUrl(path: string): string { return `${this.origin()}/api/rest_v1/${path.replace(/^\/+/, '')}` }
  coreRestUrl(path: string): string { return `${this.origin()}/w/rest.php/${path.replace(/^\/+/, '')}` }
  pageUrl(title: string): string { return `${this.origin()}/wiki/${encodeURIComponent(title.replace(/ /g, '_'))}` }
  dbName(): string {
    if (this.authority.indexOf('wikidata') >= 0) return 'wikidatawiki'
    if (this.authority.indexOf('commons') >= 0) return 'commonswiki'
    return `${WikiSite.subdomainFor(this.languageCode).replace(/-/g, '_')}wiki`
  }
}
