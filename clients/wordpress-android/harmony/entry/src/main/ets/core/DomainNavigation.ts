import { AccountDomain } from './DomainDirectory';

export type DomainNavigation = 'contained' | 'external' | 'blocked';

export function domainDetailsUrl(domain: AccountDomain): string {
  const name = domain.domain.toLowerCase();
  if (name.length > 253 || !name.split('.').every((label: string): boolean =>
    /^[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?$/.test(label))) return '';
  const slug = domain.siteSlug;
  if (!/^[a-z0-9._-]+$/i.test(slug) || slug === '.' || slug === '..') return '';
  const entry = domain.type === 'transfer' ? 'transfer/in' : domain.type === 'redirect' ? 'redirect' : 'edit';
  return `https://wordpress.com/domains/manage/all/${name}/${entry}/${slug}`;
}

export function domainNavigation(url: string, managedDomain: string, legacySameHost: boolean = false): DomainNavigation {
  if (/[\s\\\u0000-\u001f\u007f]/.test(url)) return 'blocked';
  const match = /^https:\/\/([a-z0-9.-]+(?::[0-9]{1,5})?)(\/[^?#]*)?(?:\?[^#]*)?(?:#.*)?$/i.exec(url);
  if (!match) return 'blocked';
  if (match[1].toLowerCase() !== 'wordpress.com') return 'external';
  // 23.6 generic WPWebView routes by host; the selected-domain path gate was introduced in 23.7.
  if (legacySameHost) return 'contained';
  const path = match[2] || '/';
  let parts: string[];
  try {
    parts = path.split('/').map((part: string): string => decodeURIComponent(part));
  } catch (_) {
    return 'blocked';
  }
  if (parts.some((part: string): boolean => part === '.' || part === '..' || /[%/\\\s\u0000-\u001f\u007f]/.test(part))) {
    return 'blocked';
  }
  return parts.length >= 7 && parts[1] === 'domains' && parts[2] === 'manage' && parts[3] === 'all' &&
    parts[4].toLowerCase() === managedDomain.toLowerCase() && parts[5] === 'edit' ? 'contained' : 'external';
}
